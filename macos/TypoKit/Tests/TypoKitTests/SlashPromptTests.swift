import Testing
@testable import TypoKit

struct SlashPromptResolverTests {
  let prompts = [
    SlashPrompt(key: "/fix", aliases: ["/f"], value: "Fix grammar"),
    SlashPrompt(key: "/fix_pro", value: "Fix grammar professionally"),
    SlashPrompt(key: "/zh", value: "Translate to Chinese"),
  ]

  func resolve(_ text: String) -> ResolvedPrompt {
    SlashPromptResolver.resolve(text, defaultPrompt: "default", prompts: prompts)
  }

  @Test func leadingLineWithArguments() {
    let result = resolve("/fix hello world\nsecond line")
    #expect(result == ResolvedPrompt(text: "hello world\nsecond line", prompt: "Fix grammar", command: "/fix"))
  }

  @Test func longestKeyWins() {
    let result = resolve("/fix_pro test")
    #expect(result.command == "/fix_pro")
    #expect(result.text == "test")
  }

  @Test func trailingLine() {
    let result = resolve("first\nsecond\n/zh")
    #expect(result == ResolvedPrompt(text: "first\nsecond", prompt: "Translate to Chinese", command: "/zh"))
  }

  @Test func trailingInlineCommand() {
    let result = resolve("good morning /zh")
    #expect(result == ResolvedPrompt(text: "good morning", prompt: "Translate to Chinese", command: "/zh"))
  }

  @Test func alias() {
    #expect(resolve("/f teh cat").command == "/f")
    #expect(resolve("/f teh cat").prompt == "Fix grammar")
  }

  @Test func prefixOfAnotherWordIsNotACommand() {
    let result = resolve("/fixing things")
    #expect(result.command == nil)
    #expect(result.prompt == "default")
    #expect(result.text == "/fixing things")
  }

  @Test func middleLineIsIgnored() {
    #expect(resolve("a\n/zh\nb").command == nil)
  }

  @Test func emptyTextUsesDefault() {
    #expect(resolve("   ") == ResolvedPrompt(text: "   ", prompt: "default", command: nil))
  }

  @Test func emptyInstructionsAreSkipped() {
    let map = SlashPromptResolver.map([SlashPrompt(key: "/x", value: "  ")])
    #expect(map.isEmpty)
  }
}

struct SlashPromptValidationTests {
  @Test func triggerFormat() {
    #expect(SlashPromptValidation.isValidTrigger("/zh_cn2"))
    #expect(!SlashPromptValidation.isValidTrigger("/"))
    #expect(!SlashPromptValidation.isValidTrigger("zh"))
    #expect(!SlashPromptValidation.isValidTrigger("/zh-cn"))
    #expect(!SlashPromptValidation.isValidTrigger("/中文"))
  }

  @Test func duplicateTriggerAcrossPrompts() {
    let existing = [SlashPrompt(key: "/zh", aliases: ["/cn"], value: "x")]
    let candidate = SlashPrompt(key: "/chinese", aliases: ["/cn"], value: "y")
    #expect(SlashPromptValidation.validate(candidate, against: existing) == .duplicateTrigger("/cn"))
  }

  @Test func emptyValue() {
    #expect(SlashPromptValidation.validate(SlashPrompt(key: "/a", value: "\n"), against: []) == .emptyValue)
  }

  @Test func valid() {
    #expect(SlashPromptValidation.validate(SlashPrompt(key: "/a", value: "x"), against: []) == nil)
  }
}
