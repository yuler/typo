require "test_helper"

class FlashcardTest < ActiveSupport::TestCase
  setup do
    @account = Account.create!(name: "Personal", personal: true)
    @user = @account.users.create!(name: "Owner", role: :owner)
    @teammate = @account.users.create!(name: "Teammate", role: :member)
  end

  test "assigns account from user, default fingerprint, and widget snippet" do
    card = @user.flashcards.create!(language: "EN", category: "grammar", front: "Thanks for ___ reply.", back: "Thanks for your reply.")

    assert_equal @account, card.account
    assert_equal "en", card.language
    assert_equal "active", card.status
    assert_equal "grammar:thanks_for_your_reply", card.fingerprint
    assert_equal "Thanks for ___ reply. → Thanks for your reply.", card.widget_snippet
  end

  test "validates category, status, and language" do
    card = @user.flashcards.new(language: "english", category: "invalid", status: "unknown", front: "a", back: "b")
    assert_not card.valid?
    assert_includes card.errors[:category], "is not included in the list"
    assert_includes card.errors[:status], "is not included in the list"
    assert card.errors[:language].any?
  end

  test "fingerprint uniqueness is scoped to user and language" do
    @user.flashcards.create!(language: "en", category: "spelling", fingerprint: "spelling:x", front: "a", back: "b")

    assert_not @user.flashcards.new(language: "en", category: "spelling", fingerprint: "spelling:x", front: "c", back: "d").valid?
    assert @user.flashcards.new(language: "ja", category: "spelling", fingerprint: "spelling:x", front: "c", back: "d").valid?
    assert @teammate.flashcards.new(language: "en", category: "spelling", fingerprint: "spelling:x", front: "c", back: "d").valid?
  end

  test "daily_deck prioritizes unreviewed cards, then oldest reviewed, then higher occurrences" do
    recent = create_card("recent", occurrences_count: 5, last_reviewed_at: 1.hour.ago)
    older = create_card("older", last_reviewed_at: 2.days.ago)
    low = create_card("low")
    high = create_card("high", occurrences_count: 3)
    create_card("mastered", status: "mastered")
    create_card("dismissed", status: "dismissed")

    assert_equal [ high, low, older, recent ], @user.flashcards.daily_deck(limit: 5).to_a
  end

  test "review! updates status, reviews_count, and last_reviewed_at" do
    card = create_card("a")

    card.review!("again")
    assert_equal [ "active", 1 ], [ card.status, card.reviews_count ]
    assert_not_nil card.last_reviewed_at

    card.review!("master")
    assert_equal [ "mastered", 2 ], [ card.status, card.reviews_count ]

    card.review!("dismiss")
    assert_equal [ "dismissed", 3 ], [ card.status, card.reviews_count ]

    assert_raises(ArgumentError) { card.review!("invalid") }
  end

  test "record_distilled! deduplicates, reactivates mastered cards, and respects dismissed cards" do
    attrs = { language: "en", category: "grammar", fingerprint: "thanks_for_your", front: "Thanks for ___ reply.", back: "Thanks for your reply." }

    card = Flashcard.record_distilled!(user: @user, attributes: attrs, completion_ids: [ "c-1" ])
    assert_equal [ 1, [ "c-1" ] ], [ card.occurrences_count, card.source_completion_ids ]

    card.review!("master")
    reactivated = Flashcard.record_distilled!(user: @user, attributes: attrs, completion_ids: [ "c-2" ])
    assert_equal card.id, reactivated.id
    assert reactivated.active?
    assert_equal [ 2, [ "c-1", "c-2" ] ], [ reactivated.occurrences_count, reactivated.source_completion_ids ]

    reactivated.review!("dismiss")
    assert_nil Flashcard.record_distilled!(user: @user, attributes: attrs, completion_ids: [ "c-3" ])
    assert reactivated.reload.dismissed?

    other_language = Flashcard.record_distilled!(user: @user, attributes: attrs.merge(language: "ja"), completion_ids: [ "c-4" ])
    assert_not_equal card.id, other_language.id
  end

  test "record_distilled! merges a reused fingerprint even when the category changes" do
    attrs = { language: "en", category: "grammar", fingerprint: "thanks_for_your", front: "a", back: "b" }
    card = Flashcard.record_distilled!(user: @user, attributes: attrs, completion_ids: [ "c-1" ])

    merged = Flashcard.record_distilled!(user: @user, attributes: attrs.merge(category: "expression", fingerprint: card.fingerprint), completion_ids: [ "c-2" ])
    assert_equal card.id, merged.id
    assert_equal 1, @user.flashcards.count
  end

  private
    def create_card(name, **attributes)
      @user.flashcards.create!(language: "en", category: "grammar", fingerprint: "grammar:#{name}", front: name, back: "#{name} fix", **attributes)
    end
end
