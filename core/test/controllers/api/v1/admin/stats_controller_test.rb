require "test_helper"

class Api::V1::Admin::StatsControllerTest < ActionDispatch::IntegrationTest
  test "staff get platform stats" do
    account = Account.create!(name: "Alice", personal: true)
    today_completion = Completion.create!(
      account: account, input: "hello", output: "Hello.", provider: "typo", model: "deepseek-v4-flash",
      tokens: { input_tokens: 100_000, output_tokens: 50_000, cached_tokens: 20_000 }, status: "success"
    )
    Completion.create!(
      account: account, input: "byok", output: "Byok.", provider: "deepseek", model: "deepseek-chat",
      tokens: { input_tokens: 10_000, output_tokens: 5_000, cached_tokens: 0 }, status: "success",
      created_at: 3.days.ago
    )
    sign_in_with_cookie(Identity.create!(email: "staff@#{SecureRandom.hex}.com", staff: true))

    get api_v1_admin_stats_url
    assert_response :success

    json = JSON.parse(response.body)
    assert_equal Account.count, json["accounts_count"]
    assert_equal Completion.count, json["completions_count"]
    assert_equal "CNY", json["currency"]
    assert json.dig("platform", "total_tokens") >= 170_000
    assert_not json.key?("providers")
    assert_not json.key?("byok")

    today_key = today_completion.created_at.utc.to_date.iso8601
    byok_day_key = 3.days.ago.utc.to_date.iso8601
    today_bucket = json["platform_daily"].find { it["date"] == today_key }
    assert today_bucket, "expected platform_daily to include #{today_key}"
    assert today_bucket["completions"] >= 1
    assert today_bucket["total_tokens"] >= 170_000
    assert_nil json["platform_daily"].find { it["date"] == byok_day_key }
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
