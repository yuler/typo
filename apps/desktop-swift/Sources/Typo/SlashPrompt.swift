import Foundation

struct SlashPrompt: Codable, Identifiable, Hashable {
    var id: String?
    var key: String
    var aliases: [String]
    var value: String

    init(id: String? = nil, key: String, aliases: [String] = [], value: String) {
        self.id = id
        self.key = key
        self.aliases = aliases
        self.value = value
    }

    private enum CodingKeys: String, CodingKey { case id, key, aliases, value }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id)
        key = try c.decode(String.self, forKey: .key)
        value = try c.decode(String.self, forKey: .value)
        aliases = try c.decodeIfPresent([String].self, forKey: .aliases) ?? []
    }
}

struct ResolvedPrompt {
    var text: String
    var prompt: String
    var command: String
}

enum SlashPrompts {
    static func parseMap(_ prompts: [SlashPrompt]) -> [String: String] {
        var map: [String: String] = [:]
        for item in prompts {
            let key = item.key.trimmingCharacters(in: .whitespacesAndNewlines)
            let value = item.value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard key.hasPrefix("/"), !value.isEmpty else { continue }
            map[key] = value
            for alias in item.aliases {
                let trimmed = alias.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.hasPrefix("/") { map[trimmed] = value }
            }
        }
        return map
    }

    static func resolve(text: String, defaultPrompt: String, map: [String: String]) -> ResolvedPrompt {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return ResolvedPrompt(text: text, prompt: defaultPrompt, command: "")
        }
        let lines = trimmed.split(whereSeparator: \.isNewline).map(String.init)
        let first = lines.first?.trimmingCharacters(in: .whitespaces) ?? ""
        let last = lines.last?.trimmingCharacters(in: .whitespaces) ?? ""
        let keys = map.keys.sorted { $0.count > $1.count }

        func matches(_ line: String, _ key: String) -> Bool {
            line == key || line.hasPrefix(key + " ")
        }

        for key in keys {
            guard let def = map[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !def.isEmpty else { continue }
            let commandLine: String
            let contentLines: [String]
            if matches(first, key) {
                commandLine = first
                contentLines = Array(lines.dropFirst())
            } else if matches(last, key) {
                commandLine = last
                contentLines = Array(lines.dropLast())
            } else {
                continue
            }
            let args = String(commandLine.dropFirst(key.count)).trimmingCharacters(in: .whitespaces)
            var content = contentLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !args.isEmpty {
                content = content.isEmpty ? args : "\(args)\n\(content)"
            }
            return ResolvedPrompt(text: content, prompt: def, command: key)
        }
        return ResolvedPrompt(text: text, prompt: defaultPrompt, command: "")
    }
}
