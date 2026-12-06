import Foundation

final class GeminiEnhancer {
    private let endpoint = "https://generativelanguage.googleapis.com/v1beta/interactions"
    private let model = "gemini-nano-banana-2.1"
    private let apiRevision = "2026-05-20"

    private let restorationPrompt = """
    Automatically restore and enhance this photo so it is crisp and clean enough for high-resolution 300 DPI printing. Improve overall sharpness, clarity, micro-contrast, natural lighting, and edge and facial details, while removing pixelation, compression artifacts, blur, dust, and aging noise. Strictly preserve the exact original composition, framing, aspect ratio, faces, likeness, expressions, clothing, text, and natural colors without adding, removing, or hallucinating any new objects or people.
    """

    private var configDirectoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Paperframe", isDirectory: true)
    }

    private var configFileURL: URL {
        configDirectoryURL.appendingPathComponent("config.json")
    }

    func getApiKey() -> String? {
        if let data = try? Data(contentsOf: configFileURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let stored = json["geminiApiKey"] as? String {
            let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                return trimmed
            }
        }
        if let envKey = ProcessInfo.processInfo.environment["GEMINI_API_KEY"]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !envKey.isEmpty {
            return envKey
        }
        return nil
    }

    func hasApiKey() -> Bool {
        getApiKey() != nil
    }

    func maskedKey() -> String {
        guard let key = getApiKey() else { return "" }
        if key.count <= 8 {
            return String(repeating: "•", count: key.count)
        }
        let prefix = key.prefix(4)
        let suffix = key.suffix(4)
        return "\(prefix)…\(suffix)"
    }

    func saveApiKey(_ rawKey: String) throws {
        let trimmed = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            clearApiKey()
            return
        }
        try FileManager.default.createDirectory(at: configDirectoryURL, withIntermediateDirectories: true)
        var existing: [String: Any] = [:]
        if let data = try? Data(contentsOf: configFileURL),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            existing = json
        }
        existing["geminiApiKey"] = trimmed
        let data = try JSONSerialization.data(withJSONObject: existing, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: configFileURL, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: configFileURL.path)
    }

    func clearApiKey() {
        guard let data = try? Data(contentsOf: configFileURL),
              var json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }
        json.removeValue(forKey: "geminiApiKey")
        if let updated = try? JSONSerialization.data(withJSONObject: json, options: [.prettyPrinted, .sortedKeys]) {
            try? updated.write(to: configFileURL, options: .atomic)
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: configFileURL.path)
        }
    }

    func enhance(dataUrl: String, resolution: String, completion: @escaping (Result<String, Error>) -> Void) {
        guard let apiKey = getApiKey() else {
            DispatchQueue.main.async {
                completion(.failure(GeminiEnhancerError.missingApiKey))
            }
            return
        }

        guard let parsed = splitDataURL(dataUrl) else {
            DispatchQueue.main.async {
                completion(.failure(GeminiEnhancerError.invalidImage))
            }
            return
        }

        guard let url = URL(string: endpoint) else {
            DispatchQueue.main.async {
                completion(.failure(GeminiEnhancerError.network("Invalid Gemini API endpoint URL.")))
            }
            return
        }

        let imageSize = (resolution == "4K") ? "4K" : "2K"

        let payload: [String: Any] = [
            "model": model,
            "store": false,
            "input": [
                [
                    "type": "text",
                    "text": restorationPrompt
                ],
                [
                    "type": "image",
                    "mime_type": parsed.mime,
                    "data": parsed.base64
                ]
            ],
            "response_format": [
                "type": "image",
                "image_size": imageSize
            ]
        ]

        guard let bodyData = try? JSONSerialization.data(withJSONObject: payload) else {
            DispatchQueue.main.async {
                completion(.failure(GeminiEnhancerError.invalidImage))
            }
            return
        }

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 120
        config.timeoutIntervalForResource = 120
        let session = URLSession(configuration: config)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.httpBody = bodyData
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiRevision, forHTTPHeaderField: "Api-Revision")

        session.dataTask(with: request) { data, response, error in
            if let error {
                DispatchQueue.main.async {
                    completion(.failure(GeminiEnhancerError.network(error.localizedDescription)))
                }
                return
            }

            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard let data else {
                DispatchQueue.main.async {
                    completion(.failure(GeminiEnhancerError.network("Empty response from Gemini API.")))
                }
                return
            }

            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]

            if !(200...299).contains(status) {
                let apiMsg = Self.extractErrorMessage(from: json)
                let err: GeminiEnhancerError
                if status == 401 || status == 403 {
                    err = .unauthorized(apiMsg ?? "Your Gemini API key was rejected or lacks permission.")
                } else if status == 429 {
                    err = .quotaExceeded(apiMsg ?? "Gemini image quota exceeded. Make sure billing is enabled on your Google AI Studio project.")
                } else {
                    err = .apiError(status, apiMsg ?? "Request failed with HTTP \(status).")
                }
                DispatchQueue.main.async {
                    completion(.failure(err))
                }
                return
            }

            guard let json,
                  let imageResult = Self.extractOutputImage(from: json) else {
                let fallbackText = json.flatMap { Self.extractOutputText(from: $0) }
                DispatchQueue.main.async {
                    completion(.failure(GeminiEnhancerError.noImageReturned(fallbackText)))
                }
                return
            }

            let resultDataUrl = "data:\(imageResult.mime);base64,\(imageResult.base64)"
            DispatchQueue.main.async {
                completion(.success(resultDataUrl))
            }
        }.resume()
    }

    private func splitDataURL(_ dataUrl: String) -> (mime: String, base64: String)? {
        guard let comma = dataUrl.firstIndex(of: ",") else { return nil }
        let header = String(dataUrl[..<comma])
        let base64 = String(dataUrl[dataUrl.index(after: comma)...])
        guard !base64.isEmpty else { return nil }

        var mime = "image/png"
        if header.hasPrefix("data:") {
            let withoutPrefix = header.dropFirst(5)
            if let semi = withoutPrefix.firstIndex(of: ";") {
                mime = String(withoutPrefix[..<semi])
            } else if !withoutPrefix.isEmpty {
                mime = String(withoutPrefix)
            }
        }
        return (mime, base64)
    }

    private static func extractOutputImage(from json: [String: Any]) -> (mime: String, base64: String)? {
        if let steps = json["steps"] as? [[String: Any]] {
            for step in steps.reversed() {
                guard (step["type"] as? String) == "model_output",
                      let content = step["content"] as? [[String: Any]] else {
                    continue
                }
                for item in content.reversed() {
                    if (item["type"] as? String) == "image",
                       let data = item["data"] as? String, !data.isEmpty {
                        let mime = (item["mime_type"] as? String) ?? "image/png"
                        return (mime, data)
                    }
                }
            }
        }

        if let outputs = json["outputs"] as? [[String: Any]] {
            for item in outputs.reversed() {
                if (item["type"] as? String) == "image",
                   let data = item["data"] as? String, !data.isEmpty {
                    let mime = (item["mime_type"] as? String) ?? "image/png"
                    return (mime, data)
                }
            }
        }

        return nil
    }

    private static func extractOutputText(from json: [String: Any]) -> String? {
        guard let steps = json["steps"] as? [[String: Any]] else { return nil }
        for step in steps.reversed() {
            guard (step["type"] as? String) == "model_output",
                  let content = step["content"] as? [[String: Any]] else { continue }
            for item in content {
                if (item["type"] as? String) == "text",
                   let text = item["text"] as? String, !text.isEmpty {
                    return text
                }
            }
        }
        return nil
    }

    private static func extractErrorMessage(from json: [String: Any]?) -> String? {
        guard let json else { return nil }
        if let errorObj = json["error"] as? [String: Any],
           let message = errorObj["message"] as? String {
            return message
        }
        if let message = json["message"] as? String {
            return message
        }
        return nil
    }
}

enum GeminiEnhancerError: LocalizedError {
    case missingApiKey
    case invalidImage
    case unauthorized(String)
    case quotaExceeded(String)
    case apiError(Int, String)
    case noImageReturned(String?)
    case network(String)

    var errorDescription: String? {
        switch self {
        case .missingApiKey:
            return "Please add your Gemini API key first."
        case .invalidImage:
            return "Could not prepare the image for Gemini."
        case .unauthorized(let msg):
            return "API key error: \(msg)"
        case .quotaExceeded(let msg):
            return "Gemini quota limit: \(msg)"
        case .apiError(_, let msg):
            return "Gemini API error: \(msg)"
        case .noImageReturned(let note):
            if let note, !note.isEmpty {
                return "Gemini did not return an image: \(note)"
            }
            return "Gemini did not return an enhanced image."
        case .network(let msg):
            return "Network error: \(msg)"
        }
    }
}
