require "test_helper"

class Api::V1::SessionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @identity = Identity.create!(email: "test@#{SecureRandom.hex}.com")
    @account = Account.create!(name: "Test Account", personal: true)
    @user = User.create!(identity: @identity, account: @account, name: "Test User", role: "owner")
    @session = @identity.sessions.create!(user_agent: "TestAgent", ip_address: "127.0.0.1")
  end

  test "should destroy session" do
    assert_difference "Session.count", -1 do
      delete api_v1_session_url, headers: { "Authorization" => "Bearer #{@session.signed_id}" }, as: :json
    end
    assert_response :no_content
  end

  test "should return unauthorized if no session" do
    delete api_v1_session_url, as: :json
    assert_response :unauthorized
  end

  test "should show session and update last_active_at" do
    assert_changes -> { @session.reload.last_active_at } do
      get api_v1_session_url, headers: { "Authorization" => "Bearer #{@session.signed_id}" }
    end
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @identity.email, json["email"]
    assert_equal @identity.display_name, json["name"]
    assert_nil json["avatar_url"]
  end

  test "should return unauthorized for show without token" do
    get api_v1_session_url
    assert_response :unauthorized
    assert_equal "Unauthorized", JSON.parse(response.body)["error"]
  end

  test "should return unauthorized for show with invalid token" do
    get api_v1_session_url, headers: { "Authorization" => "Bearer invalid_token" }
    assert_response :unauthorized
  end

  test "create sends a magic link to an existing identity and sets the pending cookie" do
    assert_difference -> { @identity.magic_links.count }, 1 do
      assert_no_difference "Identity.count" do
        post api_v1_session_url, params: { email: @identity.email }, headers: WEBSITE_HEADERS, as: :json
      end
    end

    assert_response :created
    assert_equal @identity.email, JSON.parse(response.body)["email"]
    assert cookies[:pending_authentication_token].present?
    assert_nil response.headers["X-Magic-Link-Code"]
  end

  test "create signs up an unknown email" do
    assert_difference "Identity.count", 1 do
      post api_v1_session_url, params: { email: "New@Example.com " }, headers: WEBSITE_HEADERS, as: :json
    end

    assert_response :created
    assert_equal "new@example.com", JSON.parse(response.body)["email"]
  end

  test "create rejects an invalid email" do
    post api_v1_session_url, params: { email: "not-an-email" }, headers: WEBSITE_HEADERS, as: :json
    assert_response :unprocessable_entity
  end

  test "create requires an email" do
    post api_v1_session_url, params: {}, headers: WEBSITE_HEADERS, as: :json
    assert_response :bad_request
  end

  test "create requires the X-Requested-With header" do
    assert_no_difference "MagicLink.count" do
      post api_v1_session_url, params: { email: @identity.email }, as: :json
    end
    assert_response :forbidden
  end

  test "create requires a JSON body" do
    assert_no_difference "MagicLink.count" do
      post api_v1_session_url, params: { email: @identity.email }, headers: { "X-Requested-With" => "XMLHttpRequest" }
    end
    assert_response :forbidden
  end

  test "show accepts the session cookie" do
    sign_in_with_cookie(@identity)

    get api_v1_session_url
    assert_response :success
    assert_equal @identity.email, JSON.parse(response.body)["email"]
  end

  test "destroy with the session cookie signs out and clears the cookie" do
    session = sign_in_with_cookie(@identity)

    delete api_v1_session_url, headers: WEBSITE_HEADERS, as: :json
    assert_response :no_content
    assert_not Session.exists?(session.id)
    assert cookies[:session_token].blank?

    get api_v1_session_url
    assert_response :unauthorized
  end

  test "destroy with the session cookie requires the X-Requested-With header" do
    session = sign_in_with_cookie(@identity)

    delete api_v1_session_url, as: :json
    assert_response :forbidden
    assert Session.exists?(session.id)
  end
end
