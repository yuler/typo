require "test_helper"

class Api::V1::StatsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @identity = Identity.create!(email: "test@#{SecureRandom.hex}.com")
    @account = Account.create!(name: "Test Account", personal: true)
    @user = User.create!(identity: @identity, account: @account, name: "Test User", role: "owner")
    @session = @identity.sessions.create!(user_agent: "TestAgent", ip_address: "127.0.0.1")
    Completion.create!(
      account: @account,
      user: @user,
      input: "test",
      output: "Test.",
      provider: "typo",
      model: "deepseek-v4-flash",
      tokens: { input_tokens: 100_000, output_tokens: 50_000, cached_tokens: 10_000 },
      prompt_key: "/default",
      status: "success"
    )
    Completion.create!(
      account: @account,
      user: @user,
      input: "byok",
      output: "BYOK.",
      provider: "deepseek",
      model: "deepseek-chat",
      tokens: { prompt_tokens: 50_000, completion_tokens: 20_000 },
      prompt_key: "/default",
      status: "success"
    )
  end

  test "should get stats when authenticated" do
    get api_v1_stats_url, headers: { "Authorization" => "Bearer #{@session.signed_id}" }, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal 2, json["completions"]
    assert_equal 0, json["slash_prompts"]
    assert_equal 0, json["flashcards"]
    assert_equal "CNY", json.dig("ai", "currency")
    assert_equal 160_000, json.dig("ai", "platform", "total_tokens")
    assert_equal 70_000, json.dig("ai", "byok", "total_tokens")
    assert_equal 230_000, json.dig("ai", "total", "total_tokens")
    assert json.dig("ai", "platform", "cost_cny") > 0
    assert json.dig("ai", "byok", "cost_cny") > 0
  end

  test "should return unauthorized if not authenticated" do
    get api_v1_stats_url, as: :json
    assert_response :unauthorized
  end
end
