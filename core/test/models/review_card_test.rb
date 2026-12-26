require "test_helper"

class ReviewCardTest < ActiveSupport::TestCase
  setup do
    @account = Account.create!(name: "Personal", personal: true)
    @other_account = Account.create!(name: "Other", personal: true)
  end

  test "valid with required attributes and assigns default fingerprint and widget snippet" do
    card = ReviewCard.create!(
      account: @account,
      category: "grammar",
      front: "Thanks for ___ reply.",
      back: "Thanks for your reply.",
      explanation: "Use possessive your before a noun."
    )

    assert card.persisted?
    assert_equal "active", card.status
    assert_equal "grammar:thanks_for_your_reply", card.fingerprint
    assert_equal "Thanks for ___ reply. → Thanks for your reply.", card.widget_snippet
  end

  test "validates category and status inclusion" do
    card = ReviewCard.new(account: @account, category: "invalid", status: "unknown", front: "a", back: "b")
    assert_not card.valid?
    assert_includes card.errors[:category], "is not included in the list"
    assert_includes card.errors[:status], "is not included in the list"
  end

  test "fingerprint uniqueness is scoped to account" do
    ReviewCard.create!(account: @account, category: "spelling", fingerprint: "spelling:reply_vs_replay", front: "a", back: "b")

    duplicate = ReviewCard.new(account: @account, category: "spelling", fingerprint: "spelling:reply_vs_replay", front: "c", back: "d")
    assert_not duplicate.valid?

    other = ReviewCard.new(account: @other_account, category: "spelling", fingerprint: "spelling:reply_vs_replay", front: "c", back: "d")
    assert other.valid?
  end

  test "daily_deck prioritizes unreviewed cards, then oldest reviewed, then higher occurrences" do
    reviewed_recently = ReviewCard.create!(
      account: @account, category: "grammar", fingerprint: "grammar:recent",
      front: "recent", back: "recent fix", occurrences_count: 5, last_reviewed_at: 1.hour.ago
    )
    reviewed_older = ReviewCard.create!(
      account: @account, category: "grammar", fingerprint: "grammar:older",
      front: "older", back: "older fix", occurrences_count: 1, last_reviewed_at: 2.days.ago
    )
    unreviewed_low = ReviewCard.create!(
      account: @account, category: "spelling", fingerprint: "spelling:low",
      front: "low", back: "low fix", occurrences_count: 1
    )
    unreviewed_high = ReviewCard.create!(
      account: @account, category: "grammar", fingerprint: "grammar:high",
      front: "high", back: "high fix", occurrences_count: 3
    )
    ReviewCard.create!(
      account: @account, category: "vocabulary", fingerprint: "vocabulary:mastered",
      front: "done", back: "done", status: "mastered"
    )
    ReviewCard.create!(
      account: @account, category: "vocabulary", fingerprint: "vocabulary:dismissed",
      front: "skip", back: "skip", status: "dismissed"
    )

    deck = @account.review_cards.daily_deck(limit: 5).to_a
    assert_equal [ unreviewed_high, unreviewed_low, reviewed_older, reviewed_recently ], deck
  end

  test "review! updates status, reviews_count, and last_reviewed_at" do
    card = ReviewCard.create!(account: @account, category: "grammar", front: "a", back: "b")

    card.review!("again")
    assert_equal "active", card.status
    assert_equal 1, card.reviews_count
    assert_not_nil card.last_reviewed_at

    card.review!("master")
    assert_equal "mastered", card.status
    assert_equal 2, card.reviews_count

    card.review!("dismiss")
    assert_equal "dismissed", card.status
    assert_equal 3, card.reviews_count

    assert_raises(ArgumentError) { card.review!("invalid") }
  end

  test "record_distilled! deduplicates, reactivates mastered cards, and respects dismissed cards" do
    card = ReviewCard.record_distilled!(
      account: @account,
      attributes: {
        category: "grammar",
        fingerprint: "thanks_for_your",
        front: "Thanks for ___ reply.",
        back: "Thanks for your reply.",
        explanation: "Use your before nouns."
      },
      completion_ids: [ "c-1" ]
    )
    assert_equal 1, card.occurrences_count
    assert_equal [ "c-1" ], card.source_completion_ids

    card.review!("master")
    assert card.mastered?

    reactivated = ReviewCard.record_distilled!(
      account: @account,
      attributes: {
        category: "grammar",
        fingerprint: "thanks_for_your",
        front: "Thanks for ___ explanation.",
        back: "Thanks for your explanation."
      },
      completion_ids: [ "c-2" ]
    )
    assert_equal card.id, reactivated.id
    assert reactivated.active?
    assert_equal 2, reactivated.occurrences_count
    assert_equal [ "c-1", "c-2" ], reactivated.source_completion_ids

    reactivated.review!("dismiss")
    ignored = ReviewCard.record_distilled!(
      account: @account,
      attributes: {
        category: "grammar",
        fingerprint: "thanks_for_your",
        front: "Thanks for ___ reply.",
        back: "Thanks for your reply."
      },
      completion_ids: [ "c-3" ]
    )
    assert_nil ignored
    assert reactivated.reload.dismissed?
  end
end
