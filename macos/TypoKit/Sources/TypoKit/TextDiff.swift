import Foundation

/// A token-level diff between the original selection and the refined text, used to highlight
/// what changed in History. CJK characters are compared one by one, other text word by word.
public enum TextDiff {
  public enum Kind: Equatable, Sendable {
    case same, removed, inserted
  }

  public struct Segment: Equatable, Sendable {
    public var kind: Kind
    public var text: String

    public init(_ kind: Kind, _ text: String) {
      self.kind = kind
      self.text = text
    }
  }

  /// Above this many tokens per side the diff is skipped (it is quadratic) and both sides render plain.
  public static let maxTokens = 2000

  /// Segments for the original text (`same` + `removed`) and the refined text (`same` + `inserted`).
  public static func compare(_ original: String, _ refined: String) -> (original: [Segment], refined: [Segment]) {
    let a = tokenize(original)
    let b = tokenize(refined)
    guard a.count <= maxTokens, b.count <= maxTokens else {
      return ([Segment(.same, original)], [Segment(.same, refined)])
    }

    // Longest common subsequence table, filled from the end.
    let n = a.count, m = b.count
    var table = [[Int]](repeating: [Int](repeating: 0, count: m + 1), count: n + 1)
    for i in stride(from: n - 1, through: 0, by: -1) {
      for j in stride(from: m - 1, through: 0, by: -1) {
        table[i][j] = a[i] == b[j] ? table[i + 1][j + 1] + 1 : max(table[i + 1][j], table[i][j + 1])
      }
    }

    var left: [Segment] = []
    var right: [Segment] = []
    var i = 0, j = 0
    while i < n || j < m {
      if i < n, j < m, a[i] == b[j] {
        append(&left, .same, a[i])
        append(&right, .same, b[j])
        i += 1
        j += 1
      }
      else if j < m, i == n || table[i][j + 1] >= table[i + 1][j] {
        append(&right, b[j].allSatisfy(\.isWhitespace) ? .same : .inserted, b[j])
        j += 1
      }
      else {
        append(&left, a[i].allSatisfy(\.isWhitespace) ? .same : .removed, a[i])
        i += 1
      }
    }
    return (left, right)
  }

  /// Splits text into runs of letters/digits, single CJK characters, whitespace runs and single punctuation marks.
  public static func tokenize(_ text: String) -> [String] {
    enum Class { case word, space, other }
    var tokens: [String] = []
    var current = ""
    var currentClass: Class?

    func flush() {
      if !current.isEmpty { tokens.append(current) }
      current = ""
      currentClass = nil
    }

    for character in text {
      if isCJK(character) {
        flush()
        tokens.append(String(character))
        continue
      }
      let cls: Class = character.isWhitespace ? .space : (character.isLetter || character.isNumber || character == "'") ? .word : .other
      if cls == .other {
        flush()
        tokens.append(String(character))
        continue
      }
      if cls != currentClass { flush() }
      current.append(character)
      currentClass = cls
    }
    flush()
    return tokens
  }

  private static func isCJK(_ character: Character) -> Bool {
    character.unicodeScalars.contains { scalar in
      switch scalar.value {
      case 0x3040...0x30FF, // Hiragana, Katakana
           0x3400...0x4DBF, // CJK Extension A
           0x4E00...0x9FFF, // CJK Unified
           0xAC00...0xD7AF, // Hangul
           0xF900...0xFAFF, // CJK Compatibility
           0x3000...0x303F, // CJK punctuation
           0xFF00...0xFFEF: // Full-width forms
        true
      default:
        false
      }
    }
  }

  private static func append(_ segments: inout [Segment], _ kind: Kind, _ text: String) {
    if let last = segments.last, last.kind == kind {
      segments[segments.count - 1].text += text
    }
    else {
      segments.append(Segment(kind, text))
    }
  }
}
