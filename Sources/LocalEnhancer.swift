import Cocoa
import CoreImage

final class LocalEnhancer {
    private static let sharedContext = CIContext(options: [.useSoftwareRenderer: false])

    static func enhance(dataUrl: String, completion: @escaping (Result<String, Error>) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            guard let decoded = decodeDataURL(dataUrl),
                  let initialImage = CIImage(data: decoded.data, options: [.applyOrientationProperty: true]) else {
                DispatchQueue.main.async {
                    completion(.failure(LocalEnhancerError.invalidImage))
                }
                return
            }

            var current = initialImage

            // 1. Apple's built-in auto-adjustment pipeline (exposure, contrast, tone, vibrance)
            let autoFilters = current.autoAdjustmentFilters(options: [
                .enhance: true,
                .redEye: false
            ])
            for filter in autoFilters {
                filter.setValue(current, forKey: kCIInputImageKey)
                if let output = filter.outputImage {
                    current = output
                }
            }

            // 2. Gentle noise cleanup without smoothing away real texture
            if let denoise = CIFilter(name: "CINoiseReduction") {
                denoise.setValue(current, forKey: kCIInputImageKey)
                denoise.setValue(0.015, forKey: "inputNoiseLevel")
                denoise.setValue(0.45, forKey: "inputSharpness")
                if let output = denoise.outputImage {
                    current = output
                }
            }

            // 3. Subtle print-ready luminance sharpening
            if let sharpen = CIFilter(name: "CISharpenLuminance") {
                sharpen.setValue(current, forKey: kCIInputImageKey)
                sharpen.setValue(0.35, forKey: kCIInputSharpnessKey)
                sharpen.setValue(1.5, forKey: kCIInputRadiusKey)
                if let output = sharpen.outputImage {
                    current = output
                }
            }

            let extent = initialImage.extent
            guard !extent.isEmpty,
                  let cgImage = sharedContext.createCGImage(current, from: extent) else {
                DispatchQueue.main.async {
                    completion(.failure(LocalEnhancerError.renderFailed))
                }
                return
            }

            let hasAlpha = imageHasAlpha(cgImage)
            let rep = NSBitmapImageRep(cgImage: cgImage)
            let outputData: Data?
            let outputMime: String

            if hasAlpha {
                outputData = rep.representation(using: .png, properties: [:])
                outputMime = "image/png"
            } else if let jpegData = rep.representation(using: .jpeg, properties: [.compressionFactor: 0.95]) {
                outputData = jpegData
                outputMime = "image/jpeg"
            } else {
                outputData = rep.representation(using: .png, properties: [:])
                outputMime = "image/png"
            }

            guard let finalData = outputData else {
                DispatchQueue.main.async {
                    completion(.failure(LocalEnhancerError.encodeFailed))
                }
                return
            }

            let b64 = finalData.base64EncodedString()
            let resultUrl = "data:\(outputMime);base64,\(b64)"
            DispatchQueue.main.async {
                completion(.success(resultUrl))
            }
        }
    }

    private static func imageHasAlpha(_ cgImage: CGImage) -> Bool {
        switch cgImage.alphaInfo {
        case .first, .last, .premultipliedFirst, .premultipliedLast:
            return true
        default:
            return false
        }
    }

    private static func decodeDataURL(_ dataUrl: String) -> (mime: String, data: Data)? {
        guard let comma = dataUrl.firstIndex(of: ",") else { return nil }
        let header = String(dataUrl[..<comma])
        let b64 = String(dataUrl[dataUrl.index(after: comma)...])
        guard let data = Data(base64Encoded: b64, options: .ignoreUnknownCharacters) else { return nil }

        var mime = "image/png"
        if header.hasPrefix("data:") {
            let withoutPrefix = header.dropFirst(5)
            if let semi = withoutPrefix.firstIndex(of: ";") {
                mime = String(withoutPrefix[..<semi])
            } else if !withoutPrefix.isEmpty {
                mime = String(withoutPrefix)
            }
        }
        return (mime, data)
    }
}

enum LocalEnhancerError: LocalizedError {
    case invalidImage
    case renderFailed
    case encodeFailed

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Could not read the image data for local enhancement."
        case .renderFailed:
            return "Core Image could not render the enhanced photo."
        case .encodeFailed:
            return "Could not encode the enhanced photo."
        }
    }
}
