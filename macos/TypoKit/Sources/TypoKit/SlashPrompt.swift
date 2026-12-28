import Foundation

/// A user-defined instruction triggered by `/key` (or one of its aliases) at the
/// start or end of the selected text. Mirrors `SlashPrompt` in `core/`.
public struct SlashPrompt: Codable, Identifiable, Hashable, Sendable {
  /// Server UUID, or a local UUID for prompts that have never been synced.
  public var id: String
  public var key: String
  public var aliases: [String]
  public var value: String

  public init(id: String = UUID().uuidString, key: String, aliases: [String] = [], value: String) {
    self.id = id
    self.key = key
    self.aliases = aliases
    self.value = value
  }

  enum CodingKeys: String, CodingKey { case id, key, aliases, value }

  public init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
    key = try c.decode(String.self, forKey: .key)
    value = try c.decode(String.self, forKey: .value)
    aliases = try c.decodeIfPresent([String].self, forKey: .aliases) ?? []
  }

  /// Same limit as `SlashPrompt::MAX_PROMPTS_PER_ACCOUNT`.
  public static let maxCount = 10

  /// Prompts used before the user signs in. Copied from `SlashPrompt::DEFAULT_SLASH_COMMANDS`.
  public static let defaults: [SlashPrompt] = [
    SlashPrompt(
      key: "/prompt",
      aliases: ["/p"],
      value: "Treat the slash line arguments and remaining selection together: infer the user's intent from both and rewrite or transform the material accordingly. Return only the output text with no preamble or explanation."
    ),
    SlashPrompt(key: "/zh", aliases: ["/cn"], value: "Translate the input text into Simplified Chinese while preserving meaning. Return only translated text."),
    SlashPrompt(key: "/jp", aliases: ["/ja"], value: "Translate the input text into Japanese while preserving meaning. Return only translated text."),
  ]

  /// Every trigger for this prompt: the key followed by its aliases.
  public var triggers: [String] { [key] + aliases }

  /// The first line of the instruction, for list rows.
  public var summary: String {
    value.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
  }
}

public enum SlashPromptValidation: Error, Equatable, Sendable {
  case invalidKey(String)
  case emptyValue
  case duplicateTrigger(String)
  case limitReached

  /// Same rule as the server (`/\A\/\w+\z/`): `/` followed by ASCII letters, digits or underscores.
  public static func isValidTrigger(_ trigger: String) -> Bool {
    guard trigger.count > 1, trigger.first == "/" else { return false }
    return trigger.dropFirst().allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }
  }

  /// Validates `prompt` against the rest of the library (`others` must not contain it).
  public static func validate(_ prompt: SlashPrompt, against others: [SlashPrompt]) -> SlashPromptValidation? {
    for trigger in prompt.triggers where !isValidTrigger(trigger) {
      return .invalidKey(trigger)
    }
    if prompt.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      return .emptyValue
    }
    let taken = Set(others.flatMap(\.triggers))
    if let clash = prompt.triggers.first(where: taken.contains) {
      return .duplicateTrigger(clash)
    }
    return nil
  }
}

/// The outcome of looking for a slash command in the selected text.
public struct ResolvedPrompt: Equatable, Sendable {
  public var text: String
  public var prompt: String
  /// The matched trigger, or nil when the default prompt is used.
  public var command: String?
}

/// Port of `resolve_slash_prompt` in `cli/src/slash_prompts.rs` so every client
/// treats `/key` the same way.
public enum SlashPromptResolver {
  /// Builds a lookup from every key and alias to its instruction.
  public static func map(_ prompts: [SlashPrompt]) -> [String: String] {
    var map: [String: String] = [:]
    for prompt in prompts {
      let value = prompt.value.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !value.isEmpty else { continue }
      for trigger in prompt.triggers {
        let trimmed = trigger.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("/") { map[trimmed] = value }
      }
    }
    return map
  }

  public static func resolve(_ text: String, defaultPrompt: String, prompts: [SlashPrompt]) -> ResolvedPrompt {
    resolve(text, defaultPrompt: defaultPrompt, map: map(prompts))
  }

  public static func resolve(_ text: String, defaultPrompt: String, map: [String: String]) -> ResolvedPrompt {
    let fallback = ResolvedPrompt(text: text, prompt: defaultPrompt, command: nil)
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return fallback }

    let lines = trimmed.components(separatedBy: "\n").map { $0.hasSuffix("\r") ? String($0.dropLast()) : $0 }
    let first = lines.first?.trimmingCharacters(in: .whitespaces) ?? ""
    let last = lines.last?.trimmingCharacters(in: .whitespaces) ?? ""

    // Longest first so `/fix-pro` wins over `/fix`.
    let keys = map.keys.sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }

    func matches(_ line: String, _ key: String) -> Bool {
      line == key || line.hasPrefix(key + " ")
    }

    for key in keys {
      guard let instruction = map[key], !instruction.isEmpty else { continue }

      let commandLine: String
      var contentLines: [String]
      if matches(first, key) {
        commandLine = first
        contentLines = Array(lines.dropFirst())
      }
      else if matches(last, key) {
        commandLine = last
        contentLines = Array(lines.dropLast())
      }
      else if let range = last.range(of: " " + key, options: .backwards) {
        // Trailing inline command: "some text /zh".
        let candidate = String(last[last.index(after: range.lowerBound)...])
        guard matches(candidate, key) else { continue }
        commandLine = candidate
        contentLines = Array(lines.dropLast())
        contentLines.append(String(last[..<range.lowerBound]))
      }
      else {
        continue
      }

      let args = String(commandLine.dropFirst(key.count)).trimmingCharacters(in: .whitespaces)
      let content = contentLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
      let finalText: String
      if args.isEmpty {
        finalText = content
      }
      else {
        finalText = content.isEmpty ? args : "\(args)\n\(content)".trimmingCharacters(in: .whitespacesAndNewlines)
      }
      return ResolvedPrompt(text: finalText, prompt: instruction, command: key)
    }
    return fallback
  }
}
