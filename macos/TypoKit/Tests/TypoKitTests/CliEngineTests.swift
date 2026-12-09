import Foundation
import Testing
@testable import TypoKit

final class FakeRunner: ProcessRunning, @unchecked Sendable {
  private let results: [ProcessResult]
  private let streams: [[ProcessEvent]]
  private var resultIndex = 0
  private var streamIndex = 0

  init(results: [ProcessResult] = [], streams: [[ProcessEvent]] = []) {
    self.results = results
    self.streams = streams
  }

  func run(executable: URL, arguments: [String], stdin: Data?) async throws -> ProcessResult {
    // Tests drive the runner serially; no lock needed.
    if resultIndex >= results.count {
      return ProcessResult(exitCode: 1, stdout: Data(), stderr: Data("no fixture".utf8))
    }
    let result = results[resultIndex]
    resultIndex += 1
    return result
  }

  func stream(executable: URL, arguments: [String], stdin: Data?) -> AsyncThrowingStream<ProcessEvent, Error> {
    let events: [ProcessEvent]
    if streamIndex >= streams.count {
      events = [.exited(1)]
    }
    else {
      events = streams[streamIndex]
      streamIndex += 1
    }
    return AsyncThrowingStream { continuation in
      for event in events {
        continuation.yield(event)
      }
      continuation.finish()
    }
  }
}

struct CliEngineTests {
  @Test func lastObjectPicksTrailingJSON() throws {
    let stdout = Data("noise\n{\"event\":\"done\",\"delivery\":\"pasted\"}\n".utf8)
    let data = try CLIJSON.lastObject(in: stdout)
    let result = try CLIJSON.decoder.decode(PasteResult.self, from: data)
    #expect(result.delivery == "pasted")
  }

  @Test func decodeRefineEvents() throws {
    let capturing = try CLIJSON.decoder.decode(RefineEvent.self, from: Data(#"{"event":"capturing"}"#.utf8))
    #expect(capturing == .capturing)

    let done = try CLIJSON.decoder.decode(
      RefineEvent.self,
      from: Data(#"{"event":"done","result":"Hi","provider":"typo","delivery":"pasted"}"#.utf8)
    )
    #expect(done == .done(result: "Hi", command: nil, provider: "typo", delivery: "pasted"))
  }

  @Test func decodeAuthCodeEvent() throws {
    let event = try CLIJSON.decoder.decode(
      AuthEvent.self,
      from: Data(#"{"event":"code","user_code":"ABCD-EFGH","verification_uri":"https://example.com/device","expires_in":600}"#.utf8)
    )
    guard case let .code(userCode, url, expires) = event else {
      Issue.record("expected code event")
      return
    }
    #expect(userCode == "ABCD-EFGH")
    #expect(url.host() == "example.com")
    #expect(expires == 600)
  }

  @Test func pasteUsesInjectedRunner() async throws {
    let runner = FakeRunner(results: [
      ProcessResult(
        exitCode: 0,
        stdout: Data(#"{"event":"done","delivery":"pasted"}"#.utf8),
        stderr: Data()
      ),
    ])
    let engine = CliEngine(runner: runner, executableURL: URL(fileURLWithPath: "/usr/bin/true"))
    let result = try await engine.paste("hello")
    #expect(result.delivery == "pasted")
  }

  @Test func missingCLIWhenProbeFails() async {
    let runner = FakeRunner(results: [
      ProcessResult(exitCode: 1, stdout: Data(), stderr: Data()),
    ])
    let engine = CliEngine(runner: runner)
    do {
      _ = try await engine.resolve(customPath: "/usr/bin/true")
      Issue.record("expected missing CLI")
    }
    catch let error as CliError {
      guard case .missingCLI = error else {
        Issue.record("expected missingCLI")
        return
      }
    }
    catch {
      Issue.record("unexpected error \(error)")
    }
  }
}
