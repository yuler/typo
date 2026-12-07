import Foundation
import AppKit
import Combine

/// Sideload updater against the shared latest.json feed (darwin-*-swift keys).
@MainActor
final class Updater: ObservableObject {
    static let feedURL = URL(string: "https://github.com/yuler/typo/releases/latest/download/latest.json")!
    // Same minisign public key as Tauri / Qt clients.
    static let publicKey = "RWQi4iQ6gLoiuAJHBHgrg0nNk/3aVcYokZ+2klwObacRlnqoc8jx1lPQ"

    @Published var status = "idle"
    @Published var availableVersion = ""
    @Published var notes = ""
    @Published var progress: Double = 0
    @Published var updateAvailable = false
    @Published var busy = false
    @Published var error = ""
    @Published var managedInstall = false

    private var downloadURL: URL?
    private var signatureB64 = ""

    init() {
        // App Store / sandboxed distribution is out of scope; Developer ID sideload only.
        managedInstall = Bundle.main.bundlePath.contains("/Applications/") == false
            && ProcessInfo.processInfo.environment["TYPO_MANAGED_INSTALL"] != nil
        // Actually: managed means package-managed. For Mac sideload from /Applications is normal.
        managedInstall = ProcessInfo.processInfo.environment["TYPO_MANAGED_INSTALL"] != nil
    }

    static var platformKey: String {
        #if arch(arm64)
        return "darwin-aarch64-swift"
        #else
        return "darwin-x86_64-swift"
        #endif
    }

    static func compareVersions(_ a: String, _ b: String) -> ComparisonResult {
        let na = a.hasPrefix("v") ? String(a.dropFirst()) : a
        let nb = b.hasPrefix("v") ? String(b.dropFirst()) : b
        return na.compare(nb, options: .numeric)
    }

    private var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
    }

    private var ignoredURL: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("typo", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("updater.json")
    }

    private var ignoredVersion: String {
        guard let data = try? Data(contentsOf: ignoredURL),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return "" }
        return obj["ignored_version"] as? String ?? ""
    }

    func ignoreAvailable() {
        let obj = ["ignored_version": availableVersion]
        if let data = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted]) {
            try? data.write(to: ignoredURL, options: .atomic)
        }
        updateAvailable = false
        status = "ignored"
    }

    func dismiss() {
        updateAvailable = false
        error = ""
        status = "idle"
    }

    func check() async {
        guard !busy else { return }
        busy = true
        status = "checking"
        error = ""
        defer { busy = false }

        if managedInstall {
            updateAvailable = false
            status = "managed"
            return
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: Self.feedURL)
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let version = root["version"] as? String,
                  let platforms = root["platforms"] as? [String: Any],
                  let platform = platforms[Self.platformKey] as? [String: Any],
                  let urlString = platform["url"] as? String,
                  let signature = platform["signature"] as? String,
                  let url = URL(string: urlString) else {
                updateAvailable = false
                status = "up-to-date"
                return
            }
            if Self.compareVersions(version, currentVersion) != .orderedDescending {
                updateAvailable = false
                status = "up-to-date"
                return
            }
            if ignoredVersion == version {
                updateAvailable = false
                status = "ignored"
                return
            }
            availableVersion = version
            notes = root["notes"] as? String ?? ""
            downloadURL = url
            signatureB64 = signature
            updateAvailable = true
            status = "available"
        } catch {
            self.error = error.localizedDescription
            status = "error"
        }
    }

    func downloadAndInstall() async {
        guard !busy, updateAvailable, let downloadURL else { return }
        busy = true
        status = "downloading"
        progress = 0
        error = ""
        defer { busy = false }

        do {
            let (tempURL, _) = try await URLSession.shared.download(from: downloadURL)
            progress = 1
            status = "verifying"
            let sigData = Data(base64Encoded: signatureB64) ?? Data()
            let sigURL = FileManager.default.temporaryDirectory.appendingPathComponent("typo-swift.sig")
            try sigData.write(to: sigURL, options: .atomic)

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/local/bin/minisign")
            // Homebrew path fallback
            let minisignPath = ["/opt/homebrew/bin/minisign", "/usr/local/bin/minisign", "/usr/bin/minisign"]
                .first { FileManager.default.isExecutableFile(atPath: $0) }
            guard let minisignPath else {
                throw NSError(domain: "Updater", code: 1, userInfo: [NSLocalizedDescriptionKey: "minisign not found"])
            }
            process.executableURL = URL(fileURLWithPath: minisignPath)
            process.arguments = ["-Vm", tempURL.path, "-x", sigURL.path, "-P", Self.publicKey]
            try process.run()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                throw NSError(domain: "Updater", code: 2, userInfo: [NSLocalizedDescriptionKey: "Signature verification failed"])
            }

            status = "installing"
            let unzip = Process()
            let extractDir = FileManager.default.temporaryDirectory.appendingPathComponent("typo-swift-update", isDirectory: true)
            try? FileManager.default.removeItem(at: extractDir)
            try FileManager.default.createDirectory(at: extractDir, withIntermediateDirectories: true)
            unzip.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
            unzip.arguments = ["-o", tempURL.path, "-d", extractDir.path]
            try unzip.run()
            unzip.waitUntilExit()

            // Expect Typo.app inside the zip.
            let appURL = extractDir.appendingPathComponent("Typo.app")
            guard FileManager.default.fileExists(atPath: appURL.path) else {
                throw NSError(domain: "Updater", code: 3, userInfo: [NSLocalizedDescriptionKey: "Typo.app missing from update archive"])
            }
            let destination = URL(fileURLWithPath: "/Applications/Typo.app")
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: appURL, to: destination)

            status = "relaunching"
            NSWorkspace.shared.open(destination)
            NSApp.terminate(nil)
        } catch {
            self.error = error.localizedDescription
            status = "error"
        }
    }
}
