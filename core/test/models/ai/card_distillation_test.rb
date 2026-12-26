require "test_helper"

class Ai::CardDistillationTest < ActiveSupport::TestCase
  FakeCompletion = Struct.new(:id, :prompt_key, :input, :output)

  test "parses fenced JSON and filters invalid items and unknown completion ids" do
    distillation = Ai::CardDistillation.new(completions: [ FakeCompletion.new("c-1", "/default", "for furture", "in the future") ])

    raw = <<~JSON
      ```json
      [
        {
          "category": "grammar",
          "fingerprint": "in_the_future",
          "front": "I will use it ___ future.",
          "back": "in the future",
          "explanation": "Use in the future instead of for future.",
          "widget_snippet": "✗ for furture → ✓ in the future",
          "source_completion_ids": ["c-1", "unknown-id"]
        },
        {
          "category": "invalid_cat",
          "front": "ignored",
          "back": "ignored"
        }
      ]
      ```
    JSON

    cards = distillation.send(:parse_cards, raw, valid_ids: [ "c-1" ])
    assert_equal 1, cards.size
    assert_equal "grammar", cards.first[:category]
    assert_equal "in_the_future", cards.first[:fingerprint]
    assert_equal [ "c-1" ], cards.first[:source_completion_ids]
  end

  test "returns empty array on malformed JSON" do
    distillation = Ai::CardDistillation.new
    assert_equal [], distillation.send(:parse_cards, "not json at all", valid_ids: [])
  end
end
