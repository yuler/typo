import Foundation

/// `major.minor.patch`, compared numerically. Pre-release suffixes are ignored.
public struct SemanticVersion: Comparable, Hashable, Sendable, CustomStringConvertible {
  public var major: Int
  public var minor: Int
  public var patch: Int

  public init(_ major: Int, _ minor: Int = 0, _ patch: Int = 0) {
    self.major = major
    self.minor = minor
    self.patch = patch
  }

  /// Accepts "1.2.3", "v1.2.3", "1.2" and "1.2.3-beta.1".
  public init?(_ string: String) {
    var core = string.trimmingCharacters(in: .whitespaces)
    if core.hasPrefix("v") || core.hasPrefix("V") { core.removeFirst() }
    if let dash = core.firstIndex(where: { $0 == "-" || $0 == "+" }) { core = String(core[..<dash]) }
    let parts = core.split(separator: ".", omittingEmptySubsequences: false)
    guard (1...3).contains(parts.count) else { return nil }
    var numbers: [Int] = []
    for part in parts {
      guard let n = Int(part), n >= 0 else { return nil }
      numbers.append(n)
    }
    while numbers.count < 3 { numbers.append(0) }
    self.init(numbers[0], numbers[1], numbers[2])
  }

  public var description: String { "\(major).\(minor).\(patch)" }

  public static func < (lhs: Self, rhs: Self) -> Bool {
    (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
  }
}
