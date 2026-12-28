require "test_helper"

class AdminControllerTest < ActionDispatch::IntegrationTest
  setup do
    @identity = Identity.create!(email: "admin-test@#{SecureRandom.hex}.com", staff: true)
    @session = @identity.sessions.create!(user_agent: "TestAgent", ip_address: "127.0.0.1")
    post session_url, params: { email: @identity.email }
    magic_link = @identity.magic_links.last
    post session_magic_link_url, params: { code: magic_link.code }
  end

  test "staff can access admin home and stats" do
    account = Account.create!(name: "Alice", personal: true)
    Completion.create!(
      account: account,
      input: "hello",
      output: "Hello.",
      provider: "typo",
      model: "deepseek-v4-flash",
      tokens: { input_tokens: 100_000, output_tokens: 50_000, cached_tokens: 20_000 },
      status: "success"
    )
    Completion.create!(
      account: account,
      input: "byok",
      output: "BYOK.",
      provider: "deepseek",
      model: "deepseek-chat",
      tokens: { prompt_tokens: 50_000, completion_tokens: 10_000 },
      status: "success"
    )

    get admin_url
    assert_response :success
    assert_select "a[href=?]", admin_stats_path

    get admin_stats_url
    assert_response :success
    assert_includes response.body, I18n.t("admin.stats.show.platform_ai_cost")
    assert_includes response.body, I18n.t("admin.stats.show.platform_tokens")
    assert_includes response.body, "¥"
    assert_includes response.body, "Alice"
  end

  test "non-staff is forbidden" do
    @identity.update!(staff: false)

    get admin_url
    assert_response :forbidden
  end
end
