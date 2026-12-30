require "test_helper"

class Ai::FlashcardDistillationTest < ActiveSupport::TestCase
  FakeCompletion = Struct.new(:id, :prompt_key, :input, :output)

  test "parses fenced JSON and drops invalid categories, languages, and unknown completion ids" do
    distillation = Ai::FlashcardDistillation.new(completions: [ FakeCompletion.new("c-1", "/default", "for furture", "in the future") ])

    raw = <<~JSON
      ```json
      [
        {
          "language": "EN",
          "category": "grammar",
          "fingerprint": "in_the_future",
          "front": "I will use it ___ future.",
          "back": "in the future",
          "source_completion_ids": ["c-1", "unknown-id"]
        },
        { "language": "ja", "category": "invalid_cat", "front": "ignored", "back": "ignored" },
        { "language": "japanese", "category": "vocabulary", "front": "ignored", "back": "ignored" }
      ]
      ```
    JSON

    cards = distillation.send(:parse_cards, raw, valid_ids: [ "c-1" ])
    assert_equal 1, cards.size
    assert_equal "en", cards.first[:language]
    assert_equal [ "c-1" ], cards.first[:source_completion_ids]
  end

  test "distinguishes failure from nothing worth learning" do
    distillation = Ai::FlashcardDistillation.new
    assert_raises(JSON::ParserError) { distillation.send(:parse_cards, "not json at all", valid_ids: []) }
    assert_raises(Ai::FlashcardDistillation::InvalidResponseError) { distillation.send(:parse_cards, "", valid_ids: []) }
    assert_raises(Ai::FlashcardDistillation::InvalidResponseError) { distillation.send(:parse_cards, "{}", valid_ids: []) }
    assert_equal [], distillation.send(:parse_cards, "[]", valid_ids: [])
  end
end
