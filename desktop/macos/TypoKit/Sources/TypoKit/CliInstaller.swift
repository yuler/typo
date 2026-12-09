import CryptoKit
import Foundation

public enum CliInstallProgress: Sendable, Equatable {
  case downloading(Double?)
  case verifying
  case extracting
  case done(URL)
}

public enum CliInstallError: LocalizedError, Sendable {
  case downloadFailed(statusCode: Int)
  case checksumMismatch
  case extractionFailed(String)
  case binaryMissing

  public var errorDescription: String? {
    switch self {
    case let .downloadFailed(code):
      "Download failed (HTTP \(code))."
    case .checksumMismatch:
      "Downloaded archive failed SHA-256 verification."
    case let .extractionFailed(detail):
      detail.isEmpty ? "Could not extract the CLI archive." : detail
    case .binaryMissing:
      "The downloaded archive did not contain the typo binary."
    }
  }
}

/// Downloads, verifies, and installs the `typo` CLI binary into `~/.local/bin/typo`.
public enum CliInstaller {
  public static let repo = "yuler/typo"

  public static var targetTriple: String {
    #if arch(arm64)
      "aarch64-apple-darwin"
    #else
      "x86_64-apple-darwin"
    #endif
  }

  public static var defaultInstallDirectory: URL {
    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin", isDirectory: true)
  }

  public static func install(
    version: String? = nil,
    installDirectory: URL = defaultInstallDirectory,
    session: URLSession = .shared,
    onProgress: @escaping @Sendable (CliInstallProgress) -> Void = { _ in }
  ) async throws -> URL {
    let archiveName = "typo-cli-\(targetTriple).tar.gz"
    let baseURLs = releaseBaseURLs(for: version)

    onProgress(.downloading(nil))
    let (archiveData, resolvedBase) = try await downloadArchive(
      archiveName: archiveName,
      baseURLs: baseURLs,
      session: session,
      onProgress: onProgress
    )

    // Verify SHA-256 when a checksum sidecar is published alongside the archive.
    let checksumURL = resolvedBase.appendingPathComponent("\(archiveName).sha256")
    if let (checksumData, response) = try? await session.data(from: checksumURL),
       (response as? HTTPURLResponse)?.statusCode == 200 {
      onProgress(.verifying)
      let expected = String(decoding: checksumData, as: UTF8.self)
        .split(whereSeparator: { $0.isWhitespace })
        .first
        .map(String.init)?
        .lowercased()
      if let expected, !expected.isEmpty {
        let digest = SHA256.hash(data: archiveData)
        let actual = digest.map { String(format: "%02x", $0) }.joined()
        if actual != expected {
          throw CliInstallError.checksumMismatch
        }
      }
    }

    onProgress(.extracting)
    let installedURL = try extractAndInstall(
      archiveData: archiveData,
      archiveName: archiveName,
      installDirectory: installDirectory
    )
    onProgress(.done(installedURL))
    return installedURL
  }

  // MARK: - Private

  private static func releaseBaseURLs(for version: String?) -> [URL] {
    var urls: [URL] = []
    if let raw = version?.trimmingCharacters(in: .whitespacesAndNewlines),
       !raw.isEmpty,
       raw != "0.0.0" {
      let tag = raw.hasPrefix("v") ? raw : "v\(raw)"
      if let tagged = URL(string: "https://github.com/\(repo)/releases/download/\(tag)") {
        urls.append(tagged)
      }
    }
    if let latest = URL(string: "https://github.com/\(repo)/releases/latest/download") {
      urls.append(latest)
    }
    return urls
  }

  private static func downloadArchive(
    archiveName: String,
    baseURLs: [URL],
    session: URLSession,
    onProgress: @escaping @Sendable (CliInstallProgress) -> Void
  ) async throws -> (Data, URL) {
    var lastError: Error = CliInstallError.downloadFailed(statusCode: 0)

    for (index, baseURL) in baseURLs.enumerated() {
      let url = baseURL.appendingPathComponent(archiveName)
      do {
        let data = try await fetchWithProgress(from: url, session: session, onProgress: onProgress)
        return (data, baseURL)
      }
      catch let error as CliInstallError {
        lastError = error
        // Fall back to `latest` if a specific version tag is not yet published (404).
        if case .downloadFailed(statusCode: 404) = error, index + 1 < baseURLs.count {
          continue
        }
        throw error
      }
      catch {
        lastError = error
        throw error
      }
    }

    throw lastError
  }

  private static func fetchWithProgress(
    from url: URL,
    session: URLSession,
    onProgress: @escaping @Sendable (CliInstallProgress) -> Void
  ) async throws -> Data {
    let (bytes, response) = try await session.bytes(from: url)
    guard let http = response as? HTTPURLResponse else {
      throw CliInstallError.downloadFailed(statusCode: 0)
    }
    guard (200...299).contains(http.statusCode) else {
      throw CliInstallError.downloadFailed(statusCode: http.statusCode)
    }

    let expectedLength = http.expectedContentLength
    var data = Data()
    if expectedLength > 0 {
      data.reserveCapacity(Int(expectedLength))
    }

    var lastReported: Double = -1
    for try await byte in bytes {
      data.append(byte)
      if expectedLength > 0 {
        let fraction = Double(data.count) / Double(expectedLength)
        if fraction - lastReported >= 0.02 || data.count == expectedLength {
          lastReported = fraction
          onProgress(.downloading(min(max(fraction, 0), 1)))
        }
      }
    }
    return data
  }

  private static func extractAndInstall(
    archiveData: Data,
    archiveName: String,
    installDirectory: URL
  ) throws -> URL {
    let fm = FileManager.default
    let tempDir = fm.temporaryDirectory.appendingPathComponent("typo-cli-install-\(UUID().uuidString)", isDirectory: true)
    try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: tempDir) }

    let archiveURL = tempDir.appendingPathComponent(archiveName)
    try archiveData.write(to: archiveURL, options: .atomic)

    let tar = Process()
    tar.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
    tar.arguments = ["-xzf", archiveURL.path, "-C", tempDir.path]
    let stderrPipe = Pipe()
    tar.standardError = stderrPipe
    try tar.run()
    tar.waitUntilExit()
    guard tar.terminationStatus == 0 else {
      let msg = String(decoding: stderrPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
      throw CliInstallError.extractionFailed(msg)
    }

    guard let extractedBin = findBinary(named: "typo", in: tempDir) else {
      throw CliInstallError.binaryMissing
    }

    try fm.createDirectory(at: installDirectory, withIntermediateDirectories: true)
    let destURL = installDirectory.appendingPathComponent("typo")
    let stagedURL = installDirectory.appendingPathComponent(".typo.tmp-\(UUID().uuidString)")
    try fm.copyItem(at: extractedBin, to: stagedURL)
    try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stagedURL.path)

    if fm.fileExists(atPath: destURL.path) {
      _ = try fm.replaceItemAt(destURL, withItemAt: stagedURL)
    }
    else {
      try fm.moveItem(at: stagedURL, to: destURL)
    }

    return destURL
  }

  private static func findBinary(named name: String, in directory: URL) -> URL? {
    let fm = FileManager.default
    guard let enumerator = fm.enumerator(
      at: directory,
      includingPropertiesForKeys: [.isRegularFileKey],
      options: [.skipsHiddenFiles]
    ) else { return nil }

    for case let url as URL in enumerator {
      if url.lastPathComponent == name,
         (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true {
        return url
      }
    }
    return nil
  }
}
