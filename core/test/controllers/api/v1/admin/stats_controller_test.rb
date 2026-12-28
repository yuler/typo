require "test_helper"

class Api::V1::Admin::StatsControllerTest < ActionDispatch::IntegrationTest
  test "staff get platform stats" do
    account = Account.create!(name: "Alice", personal: true)
    Completion.create!(
      account: account, input: "hello", output: "Hello.", provider: "typo", model: "deepseek-v4-flash",
      tokens: { input_tokens: 100_000, output_tokens: 50_000, cached_tokens: 20_000 }, status: "success"
    )
    sign_in_with_cookie(Identity.create!(email: "staff@#{SecureRandom.hex}.com", staff: true))

    get api_v1_admin_stats_url
    assert_response :success

    json = JSON.parse(response.body)
    assert_equal Account.count, json["accounts_count"]
    assert_equal Completion.count, json["completions_count"]
    assert_equal "CNY", json["currency"]
    assert json.dig("platform", "total_tokens") >= 150_000
    assert_includes json["providers"].map { it["name"] }, "typo"
    assert_includes json["personal_accounts"].map { it["slug"] }, account.slug
  end

  test "non-staff are forbidden" do
    sign_in_with_cookie(Identity.create!(email: "user@#{SecureRandom.hex}.com"))

    get api_v1_admin_stats_url
    assert_response :forbidden
  end

  test "returns 401 when unauthenticated" do
    get api_v1_admin_stats_url
    assert_response :unauthorized
  end
end
