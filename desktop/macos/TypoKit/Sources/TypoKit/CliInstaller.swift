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
  case checksumUnavailable(String)
  case checksumMismatch
  case unsafeArchiveMember(String)
  case extractionFailed(String)
  case binaryMissing

  public var errorDescription: String? {
    switch self {
    case let .downloadFailed(code):
      "Download failed (HTTP \(code))."
    case let .checksumUnavailable(detail):
      detail.isEmpty ? "Could not download the SHA-256 checksum." : detail
    case .checksumMismatch:
      "Downloaded archive failed SHA-256 verification."
    case let .unsafeArchiveMember(member):
      "The downloaded archive contains an unsafe path: \(member)"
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

    // Always verify SHA-256 against the sidecar published alongside the archive.
    // Fail closed: abort when the sidecar cannot be fetched or parsed.
    onProgress(.verifying)
    let expected = try await fetchExpectedChecksum(
      archiveName: archiveName,
      baseURL: resolvedBase,
      session: session
    )
    let digest = SHA256.hash(data: archiveData)
    let actual = digest.map { String(format: "%02x", $0) }.joined()
    if actual != expected {
      throw CliInstallError.checksumMismatch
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

  private static func fetchExpectedChecksum(
    archiveName: String,
    baseURL: URL,
    session: URLSession
  ) async throws -> String {
    let checksumURL = baseURL.appendingPathComponent("\(archiveName).sha256")
    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(from: checksumURL)
    }
    catch {
      throw CliInstallError.checksumUnavailable(
        "Could not download the SHA-256 checksum: \(error.localizedDescription)"
      )
    }

    let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
    guard statusCode == 200 else {
      throw CliInstallError.checksumUnavailable("Could not download the SHA-256 checksum (HTTP \(statusCode)).")
    }

    let expected = String(decoding: data, as: UTF8.self)
      .split(whereSeparator: { $0.isWhitespace })
      .first
      .map { String($0).lowercased() } ?? ""
    guard !expected.isEmpty else {
      throw CliInstallError.checksumUnavailable("SHA-256 checksum file was empty.")
    }
    return expected
  }

  /// Returns true when an archive member would escape the extraction directory.
  static func isUnsafeArchiveMember(_ member: String) -> Bool {
    let normalized = member.replacingOccurrences(of: "\\", with: "/")
    if normalized.hasPrefix("/") {
      return true
    }
    // Windows drive-letter absolute paths, e.g. C:/Windows.
    if normalized.count >= 2 {
      let chars = Array(normalized)
      if chars[1] == ":", chars[0].isLetter {
        return true
      }
    }
    return normalized
      .split(separator: "/", omittingEmptySubsequences: false)
      .contains { $0 == ".." }
  }

  private static func assertArchiveMembersAreSafe(archiveURL: URL) throws {
    let tar = Process()
    tar.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
    tar.arguments = ["-tzf", archiveURL.path]
    let stdoutPipe = Pipe()
    let stderrPipe = Pipe()
    tar.standardOutput = stdoutPipe
    tar.standardError = stderrPipe
    try tar.run()
    let listingData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
    let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
    tar.waitUntilExit()
    guard tar.terminationStatus == 0 else {
      let msg = String(decoding: stderrData, as: UTF8.self)
        .trimmingCharacters(in: .whitespacesAndNewlines)
      throw CliInstallError.extractionFailed(msg.isEmpty ? "Could not list the CLI archive." : msg)
    }

    let listing = String(decoding: listingData, as: UTF8.self)
    for rawLine in listing.split(separator: "\n", omittingEmptySubsequences: false) {
      let member = String(rawLine).trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
      if member.isEmpty { continue }
      if isUnsafeArchiveMember(member) {
        throw CliInstallError.unsafeArchiveMember(member)
      }
    }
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

    try assertArchiveMembersAreSafe(archiveURL: archiveURL)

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
