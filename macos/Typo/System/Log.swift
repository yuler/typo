import Foundation
import os

/// Writes to the unified log and to `~/Library/Logs/Typo/typo.log` (`Typo-dev` for Typo Dev), which Settings → General opens.
/// Never log selected text, results or tokens.
enum Log {
  private static let subsystem = Bundle.main.bundleIdentifier ?? "cc.yuler.typo.macos"
  private static let logger = Logger(subsystem: subsystem, category: "app")
  private static let queue = DispatchQueue(label: "\(subsystem).log")
  private static let maxFileSize = 2 * 1024 * 1024

  static var fileURL: URL { AppEnvironment.logsDirectory.appendingPathComponent("typo.log") }

  static func info(_ message: String) {
    logger.info("\(message, privacy: .public)")
    append("INFO", message)
  }

  static func error(_ message: String) {
    logger.error("\(message, privacy: .public)")
    append("ERROR", message)
  }

  private static func append(_ level: String, _ message: String) {
    let line = "\(Date().ISO8601Format()) [\(level)] \(message)\n"
    queue.async {
      let url = fileURL
      let fm = FileManager.default
      try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
      if let size = try? fm.attributesOfItem(atPath: url.path)[.size] as? Int, size > maxFileSize {
        let rotated = url.deletingPathExtension().appendingPathExtension("1.log")
        try? fm.removeItem(at: rotated)
        try? fm.moveItem(at: url, to: rotated)
      }
      guard let data = line.data(using: .utf8) else { return }
      if let handle = try? FileHandle(forWritingTo: url) {
        defer { try? handle.close() }
        _ = try? handle.seekToEnd()
        try? handle.write(contentsOf: data)
      }
      else {
        try? data.write(to: url)
      }
    }
  }
}
