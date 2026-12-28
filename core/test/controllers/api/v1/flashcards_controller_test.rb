require "test_helper"

class Api::V1::FlashcardsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @account, @user, @token = authenticated_account_and_token
  end

  test "unauthenticated requests return unauthorized" do
    get daily_api_v1_flashcards_url, as: :json
    assert_response :unauthorized
  end

  test "daily returns the current user's deck and meta" do
    card = create_card("for furture", occurrences_count: 2)
    create_card("stitched", status: "mastered")
    Completion.create!(account: @account, user: @user, input: "a", output: "b", status: "success")

    teammate = @account.users.create!(name: "Teammate", role: :member)
    teammate.flashcards.create!(language: "en", category: "grammar", front: "secret", back: "secret")

    get daily_api_v1_flashcards_url, headers: bearer_headers(@token), as: :json
    assert_response :success

    body = JSON.parse(response.body)
    assert_equal [ card.id ], body["cards"].map { |c| c["id"] }
    assert_equal 1, body.dig("meta", "active_count")
    assert_equal 1, body.dig("meta", "mastered_count")
    assert_equal 0, body.dig("meta", "reviewed_today_count")
    assert_equal 1, body.dig("meta", "pending_completions_count")
  end

  test "daily mixes languages by default and filters by language" do
    en = create_card("en card")
    ja = create_card("ja card", language: "ja")

    get daily_api_v1_flashcards_url, headers: bearer_headers(@token), as: :json
    assert_equal [ en.id, ja.id ].sort, JSON.parse(response.body)["cards"].map { |c| c["id"] }.sort

    get daily_api_v1_flashcards_url(language: "ja"), headers: bearer_headers(@token), as: :json
    assert_equal [ ja.id ], JSON.parse(response.body)["cards"].map { |c| c["id"] }
  end

  test "index filters by status, category, and language" do
    card = create_card("a")
    create_card("b", category: "spelling", status: "mastered")
    create_card("c", language: "ja")

    get api_v1_flashcards_url(status: "active", category: "grammar", language: "en"), headers: bearer_headers(@token), as: :json
    assert_response :success
    assert_equal [ card.id ], JSON.parse(response.body).map { |c| c["id"] }
  end

  test "review accepts decision and action params and rejects invalid values" do
    card = create_card("a")

    post review_api_v1_flashcard_url(card), params: { decision: "again" }, headers: bearer_headers(@token), as: :json
    assert_response :success
    assert_equal [ "active", 1 ], JSON.parse(response.body).values_at("status", "reviews_count")

    post review_api_v1_flashcard_url(card), params: { action: "master" }, headers: bearer_headers(@token), as: :json
    assert_equal "mastered", JSON.parse(response.body)["status"]

    post review_api_v1_flashcard_url(card), params: { decision: "bogus" }, headers: bearer_headers(@token), as: :json
    assert_response :unprocessable_entity
  end

  test "destroy removes own card and cannot touch a teammate's card" do
    card = create_card("a")
    teammate = @account.users.create!(name: "Teammate", role: :member)
    foreign = teammate.flashcards.create!(language: "en", category: "grammar", front: "x", back: "y")

    delete api_v1_flashcard_url(card), headers: bearer_headers(@token), as: :json
    assert_response :no_content
    assert_nil Flashcard.find_by(id: card.id)

    delete api_v1_flashcard_url(foreign), headers: bearer_headers(@token), as: :json
    assert_response :not_found
  end

  private
    def create_card(front, language: "en", category: "grammar", **attributes)
      @user.flashcards.create!(language: language, category: category, front: front, back: "#{front} fix", **attributes)
    end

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
