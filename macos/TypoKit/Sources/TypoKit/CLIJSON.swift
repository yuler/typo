import Foundation

/// Shared JSON coding for CLI `--json` / NDJSON payloads (ISO 8601 with fractional seconds).
public enum CLIJSON {
  public static var decoder: JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
      let string = try decoder.singleValueContainer().decode(String.self)
      if let date = try? Date(string, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) {
        return date
      }
      if let date = try? Date(string, strategy: Date.ISO8601FormatStyle()) {
        return date
      }
      throw DecodingError.dataCorrupted(
        .init(codingPath: decoder.codingPath, debugDescription: "Invalid date: \(string)")
      )
    }
    return decoder
  }

  /// Last parseable JSON object among newline-delimited stdout lines (Omarchy oneshot rule).
  public static func lastObject(in stdout: Data) throws -> Data {
    let text = String(decoding: stdout, as: UTF8.self)
    for line in text.split(whereSeparator: \.isNewline).reversed() {
      let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
      guard trimmed.hasPrefix("{") || trimmed.hasPrefix("[") else { continue }
      if let data = trimmed.data(using: .utf8),
         (try? JSONSerialization.jsonObject(with: data)) != nil {
        return data
      }
    }
    throw CliError.decoding("No JSON object in CLI stdout")
  }
}
