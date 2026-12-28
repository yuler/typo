require "test_helper"

class Api::V1::Completions::RecordsControllerTest < ActionDispatch::IntegrationTest
  test "unauthenticated request returns unauthorized" do
    post api_v1_records_url, params: { input: "hello", output: "Hello.", provider: "deepseek" }, as: :json
    assert_response :unauthorized
  end

  test "authenticated user records a direct provider completion" do
    account = Account.create!(name: "Personal", personal: true)
    identity = Identity.create!(email: "record-#{SecureRandom.hex(4)}@example.com")
    user = identity.users.create!(account: account, role: :owner, name: "Test User")
    token = identity.signed_id(purpose: :api_token)

    assert_difference -> { Completion.count }, 1 do
      post api_v1_records_url,
           params: {
             input: "teh world",
             output: "the world",
             prompt: "Fix typos",
             prompt_key: "/fix",
             provider: "deepseek",
             model: "deepseek-chat",
             duration_ms: 420,
             tokens: { prompt_tokens: 12, completion_tokens: 8, total_tokens: 20 }
           },
           headers: { "Authorization" => "Bearer #{token}" },
           as: :json
    end
    assert_response :created

    completion = Completion.last
    assert_equal account, completion.account
    assert_equal user, completion.user
    assert_equal "teh world", completion.input
    assert_equal "the world", completion.output
    assert_equal "Fix typos", completion.prompt
    assert_equal "/fix", completion.prompt_key
    assert_equal "deepseek", completion.provider
    assert_equal "deepseek-chat", completion.model
    assert_equal 420, completion.duration_ms
    assert_equal "success", completion.status
    assert_equal({ "prompt_tokens" => 12, "completion_tokens" => 8, "total_tokens" => 20 }, completion.tokens)
    assert_equal 12, completion.input_tokens
    assert_equal 8, completion.output_tokens
    assert_equal 0, completion.cached_tokens
    assert completion.cost_usd.to_f > 0
  end

  test "rejects invalid provider" do
    account = Account.create!(name: "Personal", personal: true)
    identity = Identity.create!(email: "bad-provider-#{SecureRandom.hex(4)}@example.com")
    identity.users.create!(account: account, role: :owner, name: "Test User")
    token = identity.signed_id(purpose: :api_token)

    assert_no_difference -> { Completion.count } do
      post api_v1_records_url,
           params: { input: "hello", output: "Hello.", provider: "unknown" },
           headers: { "Authorization" => "Bearer #{token}" },
           as: :json
    end
    assert_response :unprocessable_entity
  end
end
