require "test_helper"

class Api::V1::My::SessionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @identity = Identity.create!(email: "sessions@#{SecureRandom.hex}.com")
    @other_session = @identity.sessions.create!(kind: "desktop", user_agent: "Typo Desktop/1.6.0 (macOS; mbp)", ip_address: "1.1.1.1")
    @current_session = sign_in_with_cookie(@identity)
  end

  test "lists the identity's sessions and flags the current one" do
    Identity.create!(email: "stranger@#{SecureRandom.hex}.com").sessions.create!

    get api_v1_my_sessions_url
    assert_response :success

    json = JSON.parse(response.body)
    assert_equal [ @current_session.id, @other_session.id ], json.map { it["id"] }
    assert_equal [ true, false ], json.map { it["current"] }
    assert_equal "desktop", json.last["kind"]
    assert_equal "v1.6.0", json.last["desktop_version"]
    assert json.last["user_agent_summary"].present?
  end

  test "revokes another session" do
    assert_difference "Session.count", -1 do
      delete api_v1_my_session_url(@other_session), headers: WEBSITE_HEADERS, as: :json
    end
    assert_response :no_content

    get api_v1_my_sessions_url
    assert_response :success
  end

  test "revoking the current session signs out" do
    delete api_v1_my_session_url(@current_session), headers: WEBSITE_HEADERS, as: :json
    assert_response :no_content
    assert cookies[:session_token].blank?

    get api_v1_my_sessions_url
    assert_response :unauthorized
  end

  test "cannot revoke another identity's session" do
    stranger = Identity.create!(email: "stranger@#{SecureRandom.hex}.com").sessions.create!

    delete api_v1_my_session_url(stranger), headers: WEBSITE_HEADERS, as: :json
    assert_response :not_found
    assert Session.exists?(stranger.id)
  end

  test "revoking requires the X-Requested-With header" do
    assert_no_difference "Session.count" do
      delete api_v1_my_session_url(@other_session), as: :json
    end
    assert_response :forbidden
  end

  test "returns 401 when unauthenticated" do
    delete api_v1_session_url, headers: WEBSITE_HEADERS, as: :json

    get api_v1_my_sessions_url
    assert_response :unauthorized
  end
end
