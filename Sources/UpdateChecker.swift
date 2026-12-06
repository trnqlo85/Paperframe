import Cocoa

final class UpdateChecker {
    private let owner = "trnqlo85"
    private let repo = "Paperframe"
    private let lastCheckKey = "paperframe.lastUpdateCheck"
    private let autoCheckKey = "paperframe.autoCheckUpdates"
    private let checkIntervalSeconds: TimeInterval = 86400 // 24 hours

    var onUpdateAvailable: (([String: Any]) -> Void)?

    var isAutoCheckEnabled: Bool {
        get {
            if UserDefaults.standard.object(forKey: autoCheckKey) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: autoCheckKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: autoCheckKey)
        }
    }

    var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    var architectureTag: String {
        #if arch(arm64)
        return "arm64"
        #elseif arch(x86_64)
        return "x86_64"
        #else
        return "unknown"
        #endif
    }

    func checkIfDue() {
        guard isAutoCheckEnabled else { return }
        let last = UserDefaults.standard.double(forKey: lastCheckKey)
        let now = Date().timeIntervalSince1970
        if last == 0 || (now - last) >= checkIntervalSeconds {
            checkNow(manual: false)
        }
    }

    func checkNow(manual: Bool) {
        let urlString = "https://api.github.com/repos/\(owner)/\(repo)/releases/latest"
        guard let url = URL(string: urlString) else { return }

        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("Paperframe/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }

            if let error {
                if manual {
                    DispatchQueue.main.async {
                        self.showInfoAlert(
                            title: "Could Not Check for Updates",
                            message: "Paperframe could not reach GitHub right now (\(error.localizedDescription)). Please try again later."
                        )
                    }
                }
                return
            }

            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tagName = json["tag_name"] as? String else {
                if manual {
                    DispatchQueue.main.async {
                        self.showInfoAlert(
                            title: "Update Check Unavailable",
                            message: "No published release information was returned from GitHub."
                        )
                    }
                }
                return
            }

            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: self.lastCheckKey)

            let remoteVersion = Self.normalizeVersion(tagName)
            let localVersion = Self.normalizeVersion(self.currentVersion)

            if Self.isVersion(remoteVersion, newerThan: localVersion) {
                let htmlUrl = (json["html_url"] as? String) ?? "https://github.com/\(self.owner)/\(self.repo)/releases/latest"
                let notes = (json["body"] as? String) ?? ""
                let assets = (json["assets"] as? [[String: Any]]) ?? []
                let downloadUrl = self.bestDownloadURL(from: assets) ?? htmlUrl

                let payload: [String: Any] = [
                    "version": remoteVersion,
                    "currentVersion": localVersion,
                    "releaseUrl": htmlUrl,
                    "downloadUrl": downloadUrl,
                    "notes": notes,
                    "arch": self.architectureTag
                ]

                DispatchQueue.main.async {
                    self.onUpdateAvailable?(payload)
                }
            } else if manual {
                DispatchQueue.main.async {
                    self.showInfoAlert(
                        title: "Paperframe Is Up to Date",
                        message: "You are running the latest version (v\(localVersion))."
                    )
                }
            }
        }.resume()
    }

    private func bestDownloadURL(from assets: [[String: Any]]) -> String? {
        let arch = architectureTag
        let dmgAssets = assets.compactMap { asset -> (name: String, url: String)? in
            guard let name = asset["name"] as? String,
                  let url = asset["browser_download_url"] as? String,
                  name.lowercased().hasSuffix(".dmg") else {
                return nil
            }
            return (name, url)
        }

        if let exact = dmgAssets.first(where: { $0.name.lowercased().contains(arch.lowercased()) }) {
            return exact.url
        }
        if let universal = dmgAssets.first(where: { $0.name.lowercased().contains("universal") }) {
            return universal.url
        }
        return dmgAssets.first?.url
    }

    private func showInfoAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    static func normalizeVersion(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasPrefix("v") {
            return String(trimmed.dropFirst())
        }
        return trimmed
    }

    static func isVersion(_ remote: String, newerThan local: String) -> Bool {
        let rParts = parseComponents(remote)
        let lParts = parseComponents(local)
        let maxCount = max(rParts.count, lParts.count)
        for idx in 0..<maxCount {
            let r = idx < rParts.count ? rParts[idx] : 0
            let l = idx < lParts.count ? lParts[idx] : 0
            if r != l {
                return r > l
            }
        }
        return false
    }

    private static func parseComponents(_ version: String) -> [Int] {
        let core = version.split(separator: "-", maxSplits: 1).first.map(String.init) ?? version
        return core.split(separator: ".").map { Int($0) ?? 0 }
    }
}
