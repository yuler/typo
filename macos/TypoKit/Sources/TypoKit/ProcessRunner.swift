import Foundation

public struct ProcessResult: Sendable {
  public var exitCode: Int32
  public var stdout: Data
  public var stderr: Data

  public init(exitCode: Int32, stdout: Data, stderr: Data) {
    self.exitCode = exitCode
    self.stdout = stdout
    self.stderr = stderr
  }
}

public enum ProcessEvent: Sendable {
  case stdoutLine(String)
  case stderrLine(String)
  case exited(Int32)
}

public protocol ProcessRunning: Sendable {
  func run(executable: URL, arguments: [String], stdin: Data?) async throws -> ProcessResult
  func stream(executable: URL, arguments: [String], stdin: Data?) -> AsyncThrowingStream<ProcessEvent, Error>
}

/// Spawns a real subprocess. Safe to use from TypoKit on macOS and Linux.
public struct FoundationProcessRunner: ProcessRunning {
  public init() {}

  public func run(executable: URL, arguments: [String], stdin: Data?) async throws -> ProcessResult {
    try await withCheckedThrowingContinuation { continuation in
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          continuation.resume(returning: try Self.runSync(executable: executable, arguments: arguments, stdin: stdin))
        }
        catch {
          continuation.resume(throwing: error)
        }
      }
    }
  }

  public func stream(executable: URL, arguments: [String], stdin: Data?) -> AsyncThrowingStream<ProcessEvent, Error> {
    AsyncThrowingStream { continuation in
      let process = Process()
      process.executableURL = executable
      process.arguments = arguments
      let stdout = Pipe()
      let stderr = Pipe()
      process.standardOutput = stdout
      process.standardError = stderr
      if let stdin {
        let input = Pipe()
        process.standardInput = input
        input.fileHandleForWriting.write(stdin)
        try? input.fileHandleForWriting.close()
      }
      else {
        process.standardInput = FileHandle.nullDevice
      }

      let queue = DispatchQueue(label: "typo.cli.stream")
      let stdoutLines = LineAccumulator()
      let stderrLines = LineAccumulator()

      stdout.fileHandleForReading.readabilityHandler = { handle in
        let chunk = handle.availableData
        if chunk.isEmpty {
          handle.readabilityHandler = nil
          return
        }
        queue.async {
          for line in stdoutLines.append(chunk) {
            continuation.yield(.stdoutLine(line))
          }
        }
      }
      stderr.fileHandleForReading.readabilityHandler = { handle in
        let chunk = handle.availableData
        if chunk.isEmpty {
          handle.readabilityHandler = nil
          return
        }
        queue.async {
          for line in stderrLines.append(chunk) {
            continuation.yield(.stderrLine(line))
          }
        }
      }

      process.terminationHandler = { proc in
        queue.async {
          stdout.fileHandleForReading.readabilityHandler = nil
          stderr.fileHandleForReading.readabilityHandler = nil
          let restOut = stdout.fileHandleForReading.readDataToEndOfFile()
          let restErr = stderr.fileHandleForReading.readDataToEndOfFile()
          for line in stdoutLines.append(restOut, flush: true) {
            continuation.yield(.stdoutLine(line))
          }
          for line in stderrLines.append(restErr, flush: true) {
            continuation.yield(.stderrLine(line))
          }
          continuation.yield(.exited(proc.terminationStatus))
          continuation.finish()
        }
      }

      continuation.onTermination = { @Sendable _ in
        if process.isRunning { process.terminate() }
      }

      do {
        try process.run()
      }
      catch {
        continuation.finish(throwing: error)
      }
    }
  }

  private static func runSync(executable: URL, arguments: [String], stdin: Data?) throws -> ProcessResult {
    let process = Process()
    process.executableURL = executable
    process.arguments = arguments
    let stdout = Pipe()
    let stderr = Pipe()
    process.standardOutput = stdout
    process.standardError = stderr
    if let stdin {
      let input = Pipe()
      process.standardInput = input
      try process.run()
      input.fileHandleForWriting.write(stdin)
      try input.fileHandleForWriting.close()
    }
    else {
      process.standardInput = FileHandle.nullDevice
      try process.run()
    }
    process.waitUntilExit()
    return ProcessResult(
      exitCode: process.terminationStatus,
      stdout: stdout.fileHandleForReading.readDataToEndOfFile(),
      stderr: stderr.fileHandleForReading.readDataToEndOfFile()
    )
  }
}

/// Mutable line splitter shared only on a serial DispatchQueue.
private final class LineAccumulator: @unchecked Sendable {
  private var buffer = Data()

  func append(_ chunk: Data, flush: Bool = false) -> [String] {
    buffer.append(chunk)
    var lines: [String] = []
    while let range = buffer.range(of: Data([0x0A])) {
      let lineData = buffer.subdata(in: buffer.startIndex..<range.lowerBound)
      buffer.removeSubrange(buffer.startIndex..<range.upperBound)
      if let line = String(data: lineData, encoding: .utf8) {
        let trimmed = line.trimmingCharacters(in: CharacterSet(charactersIn: "\r"))
        if !trimmed.isEmpty { lines.append(trimmed) }
      }
    }
    if flush, !buffer.isEmpty, let line = String(data: buffer, encoding: .utf8) {
      let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
      buffer.removeAll()
      if !trimmed.isEmpty { lines.append(trimmed) }
    }
    return lines
  }
}
