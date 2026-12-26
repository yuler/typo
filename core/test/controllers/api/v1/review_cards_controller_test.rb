require "test_helper"

class Api::V1::ReviewCardsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @account, @user, @token = authenticated_account_and_token
    @original_distill_perform = Ai::CardDistillation.instance_method(:perform)
    @original_completion_perform = Ai::Completion.instance_method(:perform)
  end

  teardown do
    Ai::CardDistillation.define_method(:perform, @original_distill_perform)
    Ai::Completion.define_method(:perform, @original_completion_perform)
  end

  test "unauthenticated requests return unauthorized" do
    get daily_api_v1_review_cards_url, as: :json
    assert_response :unauthorized
  end

  test "daily returns curated deck and meta scoped to current account" do
    card1 = ReviewCard.create!(account: @account, category: "grammar", front: "for furture", back: "in the future", occurrences_count: 2)
    ReviewCard.create!(account: @account, category: "vocabulary", front: "stitched", back: "缝制的", status: "mastered")
    Completion.create!(account: @account, user: @user, prompt_key: "/default", input: "a", output: "b", status: "success")
    Completion.create!(account: @account, user: @user, prompt_key: "/zh", input: "a", output: "b", status: "success")

    other_account = Account.create!(name: "Other", personal: true)
    ReviewCard.create!(account: other_account, category: "grammar", front: "secret", back: "secret")

    get daily_api_v1_review_cards_url, headers: bearer_headers(@token), as: :json
    assert_response :success

    body = JSON.parse(response.body)
    assert_equal [ card1.id ], body["cards"].map { |c| c["id"] }
    assert_equal 1, body.dig("meta", "active_count")
    assert_equal 1, body.dig("meta", "mastered_count")
    assert_equal 0, body.dig("meta", "reviewed_today_count")
    assert_equal 1, body.dig("meta", "pending_completions_count")
  end

  test "index filters by status and category" do
    c1 = ReviewCard.create!(account: @account, category: "grammar", front: "a", back: "b")
    ReviewCard.create!(account: @account, category: "spelling", front: "c", back: "d", status: "mastered")

    get api_v1_review_cards_url(status: "active", category: "grammar"), headers: bearer_headers(@token), as: :json
    assert_response :success

    cards = JSON.parse(response.body)
    assert_equal [ c1.id ], cards.map { |c| c["id"] }
  end

  test "create and destroy manual review card" do
    post api_v1_review_cards_url,
         params: { category: "vocabulary", front: "stitched", back: "缝制的", explanation: "常作后缀 hand-stitched" },
         headers: bearer_headers(@token),
         as: :json
    assert_response :created

    card = JSON.parse(response.body)
    assert_equal "vocabulary", card["category"]
    assert_equal "vocabulary:stitched", card["fingerprint"]

    delete api_v1_review_card_url(card["id"]), headers: bearer_headers(@token), as: :json
    assert_response :no_content
    assert_nil ReviewCard.find_by(id: card["id"])
  end

  test "review supports decision and action params and rejects invalid values" do
    card = ReviewCard.create!(account: @account, category: "grammar", front: "a", back: "b")

    post review_api_v1_review_card_url(card),
         params: { decision: "again" },
         headers: bearer_headers(@token),
         as: :json
    assert_response :success
    assert_equal "active", JSON.parse(response.body)["status"]
    assert_equal 1, JSON.parse(response.body)["reviews_count"]

    post review_api_v1_review_card_url(card),
         params: { action: "master" },
         headers: bearer_headers(@token),
         as: :json
    assert_response :success
    assert_equal "mastered", JSON.parse(response.body)["status"]

    post review_api_v1_review_card_url(card),
         params: { decision: "bogus" },
         headers: bearer_headers(@token),
         as: :json
    assert_response :unprocessable_entity
  end

  test "distill runs batch distillation, async enqueue, and instant refine+distill" do
    Completion.create!(account: @account, user: @user, prompt_key: "/default", input: "for furture", output: "in the future", status: "success")

    Ai::CardDistillation.define_method(:perform) do
      [
        {
          category: "grammar",
          fingerprint: "in_the_future",
          front: "I will use it ___ future.",
          back: "in the future",
          explanation: "固定搭配用 in the future。",
          source_completion_ids: completions.map(&:id)
        }
      ]
    end
    Ai::Completion.define_method(:perform) do
      Ai::Result.new("I will use it in the future.", { "total" => 10 }, "test-model", 40, "success")
    end

    post distill_api_v1_review_cards_url, headers: bearer_headers(@token), as: :json
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal 1, body["processed_completions"]
    assert_equal 1, body["cards"].size

    assert_enqueued_with(job: ReviewCardDistillationJob) do
      post distill_api_v1_review_cards_url, params: { async: true }, headers: bearer_headers(@token), as: :json
    end
    assert_response :accepted

    post distill_api_v1_review_cards_url,
         params: { text: "I will use it for furture" },
         headers: bearer_headers(@token),
         as: :json
    assert_response :success
    refine_body = JSON.parse(response.body)
    assert_equal "I will use it in the future.", refine_body["refined_text"]
    assert_not_nil refine_body["completion_id"]
    assert_equal 1, refine_body["cards"].size
  end

  private
    def authenticated_account_and_token
      identity = Identity.create!(email: "cards-#{SecureRandom.hex(4)}@example.com")
      account = Account.create!(name: "Personal", personal: true)
      user = identity.users.create!(account: account, role: :owner, name: "Owner")
      [ account, user, identity.signed_id(purpose: :api_token) ]
    end

    def bearer_headers(token)
      { "Authorization" => "Bearer #{token}" }
    end
end
