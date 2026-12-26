require "test_helper"

class ReviewCard::DistillationTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @account = Account.create!(name: "Personal", personal: true)
    @user = @account.users.create!(name: "Owner", role: :owner)
    @original_distill_perform = Ai::CardDistillation.instance_method(:perform)
    @original_completion_perform = Ai::Completion.instance_method(:perform)
  end

  teardown do
    Ai::CardDistillation.define_method(:perform, @original_distill_perform)
    Ai::Completion.define_method(:perform, @original_completion_perform)
  end

  test "distill_account! skips /zh and /p completions without calling AI and marks them distilled" do
    called = false
    Ai::CardDistillation.define_method(:perform) do
      called = true
      []
    end

    zh = Completion.create!(account: @account, user: @user, prompt_key: "/zh", input: "hello", output: "你好", status: "success")
    qa = Completion.create!(account: @account, user: @user, prompt_key: "/p", input: "price?", output: "100", status: "success")

    result = ReviewCard::Distillation.distill_account!(@account)

    assert_not called
    assert_equal 2, result[:processed_completions]
    assert_equal 2, result[:skipped_completions]
    assert_empty result[:cards]
    assert_not_nil zh.reload.distilled_at
    assert_not_nil qa.reload.distilled_at
  end

  test "distill_account! extracts cards from candidates and is idempotent on re-run" do
    c1 = Completion.create!(
      account: @account, user: @user, prompt_key: "/default",
      input: "Ok, thanks for you replay", output: "Okay, thanks for your reply.", status: "success"
    )
    c2 = Completion.create!(
      account: @account, user: @user, prompt_key: "/default",
      input: "thanks for you explation", output: "Thanks for your explanation.", status: "success"
    )
    zh = Completion.create!(
      account: @account, user: @user, prompt_key: "/zh",
      input: "storyboard", output: "分镜", status: "success"
    )

    c1_id = c1.id
    c2_id = c2.id
    Ai::CardDistillation.define_method(:perform) do
      [
        {
          category: "grammar",
          fingerprint: "thanks_for_your",
          front: "Thanks for ___ reply / explanation.",
          back: "Thanks for your reply / explanation.",
          explanation: "名词前应使用物主代词 your。",
          widget_snippet: "✗ thanks for you → ✓ thanks for your",
          source_completion_ids: [ c1_id, c2_id ]
        }
      ]
    end

    result = ReviewCard::Distillation.distill_account!(@account)

    assert_equal 3, result[:processed_completions]
    assert_equal 1, result[:skipped_completions]
    assert_equal 1, result[:cards].size

    card = result[:cards].first
    assert_equal "grammar:thanks_for_your", card.fingerprint
    assert_equal 2, card.occurrences_count
    assert_equal @user, card.user
    assert_not_nil c1.reload.distilled_at
    assert_not_nil c2.reload.distilled_at
    assert_not_nil zh.reload.distilled_at

    second_run = ReviewCard::Distillation.distill_account!(@account)
    assert_equal 0, second_run[:processed_completions]
    assert_empty second_run[:cards]
  end

  test "refine_and_distill! refines text, persists completion, and creates cards immediately" do
    Ai::Completion.define_method(:perform) do
      Ai::Result.new("Okay, thanks for your reply.", { "total" => 15 }, "test-model", 50, "success")
    end
    Ai::CardDistillation.define_method(:perform) do
      [
        {
          category: "spelling",
          fingerprint: "reply_vs_replay",
          front: "Thanks for your [replay / reply].",
          back: "reply（回复）≠ replay（重播）",
          explanation: "reply 是回复，replay 是重播。",
          widget_snippet: "reply ≠ replay",
          source_completion_ids: completions.map(&:id)
        }
      ]
    end

    result = ReviewCard::Distillation.refine_and_distill!(
      account: @account,
      user: @user,
      text: "Ok, thanks for you replay"
    )

    assert_equal "Okay, thanks for your reply.", result[:refined_text]
    assert_not_nil result[:completion].distilled_at
    assert_equal 1, result[:cards].size
    assert_equal "spelling:reply_vs_replay", result[:cards].first.fingerprint
  end

  test "ReviewCardDistillationJob processes all pending accounts" do
    other_account = Account.create!(name: "Other", personal: true)
    Completion.create!(account: @account, prompt_key: "/default", input: "for furture", output: "in the future", status: "success")
    Completion.create!(account: other_account, prompt_key: "/default", input: "stitched", output: "stitched adj.", status: "success")

    Ai::CardDistillation.define_method(:perform) do
      [
        {
          category: "expression",
          fingerprint: "in_the_future",
          front: "I will use it ___ future.",
          back: "in the future",
          explanation: "固定搭配用 in the future。",
          source_completion_ids: completions.map(&:id)
        }
      ]
    end

    ReviewCardDistillationJob.perform_now

    assert_equal 1, @account.review_cards.count
    assert_equal 1, other_account.review_cards.count
  end
end
