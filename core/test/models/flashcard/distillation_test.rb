require "test_helper"

class Flashcard::DistillationTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @account = Account.create!(name: "Personal", personal: true)
    @user = @account.users.create!(name: "Owner", role: :owner)
    @original_perform = Ai::FlashcardDistillation.instance_method(:perform)
  end

  teardown do
    Ai::FlashcardDistillation.define_method(:perform, @original_perform)
  end

  test "content rules skip noise without calling the LLM, regardless of prompt key" do
    called = false
    Ai::FlashcardDistillation.define_method(:perform) { called = true; [] }

    same = create_completion(input: "hello", output: "hello")
    long = create_completion(input: "a" * 700, output: "b")

    assert_empty Flashcard::Distillation.new(@user).distill!
    assert_not called
    assert_not_nil same.reload.distilled_at
    assert_not_nil long.reload.distilled_at
  end

  test "custom prompt keys are sent to the LLM and cards carry the inferred language" do
    c1 = create_completion(prompt_key: "/zh", input: "thanks for you replay", output: "Thanks for your reply.")
    c2 = create_completion(prompt_key: "/jp", input: "行きて", output: "行って")
    ids = [ c1.id, c2.id ]
    seen_ids = nil

    Ai::FlashcardDistillation.define_method(:perform) do
      seen_ids = completions.map(&:id)
      [
        { language: "en", category: "grammar", fingerprint: "thanks_for_your", front: "Thanks for ___ reply.", back: "Thanks for your reply.", source_completion_ids: [ ids[0] ] },
        { language: "ja", category: "grammar", fingerprint: "te_form_of_iku", front: "行きて", back: "行って", source_completion_ids: [ ids[1] ] }
      ]
    end

    cards = Flashcard::Distillation.new(@user).distill!

    assert_equal ids.sort, seen_ids.sort
    assert_equal %w[ en ja ], cards.map(&:language).sort
    assert cards.all? { |card| card.user == @user }
    assert_not_nil c1.reload.distilled_at
  end

  test "processes newest completions first" do
    old = create_completion(input: "old", output: "older", created_at: 2.days.ago)
    new = create_completion(input: "new", output: "newer")
    order = nil
    Ai::FlashcardDistillation.define_method(:perform) { order = completions.map(&:id); [] }

    Flashcard::Distillation.new(@user).distill!

    assert_equal [ new.id, old.id ], order
  end

  test "LLM failure raises, leaves completions pending, and stops after max attempts" do
    completion = create_completion(input: "for furture", output: "in the future")
    Ai::FlashcardDistillation.define_method(:perform) { raise StandardError, "missing API key" }

    Completion::MAX_DISTILLATION_ATTEMPTS.times do
      assert_raises(StandardError) { Flashcard::Distillation.new(@user).distill! }
    end

    completion.reload
    assert_nil completion.distilled_at
    assert_equal Completion::MAX_DISTILLATION_ATTEMPTS, completion.distillation_attempts
    assert_not Completion.pending_distillation.exists?(completion.id)
  end

  test "passes known fingerprints so repeated mistakes merge" do
    @user.flashcards.create!(language: "en", category: "grammar", fingerprint: "grammar:thanks_for_your", front: "a", back: "b")
    create_completion(input: "thanks for you help", output: "Thanks for your help.")
    known = nil

    Ai::FlashcardDistillation.define_method(:perform) do
      known = known_fingerprints
      [ { language: "en", category: "grammar", fingerprint: "grammar:thanks_for_your", front: "a", back: "b", source_completion_ids: [] } ]
    end

    Flashcard::Distillation.new(@user).distill!

    assert_equal [ { language: "en", fingerprint: "grammar:thanks_for_your" } ], known
    assert_equal 1, @user.flashcards.count
    assert_equal 2, @user.flashcards.first.occurrences_count
  end

  test "FlashcardDistillationJob fans out one job per user with pending completions" do
    other = Account.create!(name: "Other", personal: true).users.create!(name: "Other", role: :owner)
    create_completion(input: "for furture", output: "in the future")
    create_completion(user: other, input: "stitched", output: "stitched adj.")

    Ai::FlashcardDistillation.define_method(:perform) do
      [ { language: "en", category: "expression", fingerprint: "in_the_future", front: "___ future", back: "in the future", source_completion_ids: completions.map(&:id) } ]
    end

    assert_enqueued_jobs 2, only: FlashcardDistillationJob do
      FlashcardDistillationJob.perform_now
    end

    perform_enqueued_jobs only: FlashcardDistillationJob

    assert_equal 1, @user.flashcards.count
    assert_equal 1, other.flashcards.count
  end

  private
    def create_completion(user: @user, prompt_key: "/default", **attributes)
      Completion.create!(account: user.account, user: user, prompt_key: prompt_key, status: "success", **attributes)
    end
end
