import Testing
@testable import TypoKit

struct TextDiffTests {
  @Test func tokenizesWordsSpacesAndCJK() {
    #expect(TextDiff.tokenize("teh cat, ok") == ["teh", " ", "cat", ",", " ", "ok"])
    #expect(TextDiff.tokenize("我爱abc") == ["我", "爱", "abc"])
  }

  @Test func marksReplacedWord() {
    let (left, right) = TextDiff.compare("teh cat sat", "the cat sat")
    #expect(left == [.init(.removed, "teh"), .init(.same, " cat sat")])
    #expect(right == [.init(.inserted, "the"), .init(.same, " cat sat")])
  }

  @Test func identicalTextIsAllSame() {
    let (left, right) = TextDiff.compare("same text", "same text")
    #expect(left == [.init(.same, "same text")])
    #expect(right == [.init(.same, "same text")])
  }

  @Test func sidesReassembleTheirText() {
    let original = "I has went to the store yesterday."
    let refined = "I went to the store yesterday!"
    let (left, right) = TextDiff.compare(original, refined)
    #expect(left.map(\.text).joined() == original)
    #expect(right.map(\.text).joined() == refined)
    #expect(right.contains { $0.kind == .inserted && $0.text == "!" })
  }

  @Test func cjkCharacterLevel() {
    let (_, right) = TextDiff.compare("我爱学习", "我喜欢学习")
    #expect(right == [.init(.same, "我"), .init(.inserted, "喜欢"), .init(.same, "学习")])
  }
}
