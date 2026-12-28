require "test_helper"

class Api::V1::Sessions::MagicLinksControllerTest < ActionDispatch::IntegrationTest
  setup do
    @identity = Identity.create!(email: "magic@#{SecureRandom.hex}.com")
  end

  test "redeeming the code starts a session and sets the session cookie" do
    request_code

    assert_difference -> { @identity.sessions.count }, 1 do
      post api_v1_session_magic_link_url, params: { code: @identity.magic_links.last.code }, headers: WEBSITE_HEADERS, as: :json
    end

    assert_response :created
    json = JSON.parse(response.body)
    assert_equal @identity.email, json["email"]
    assert_equal [], json["accounts"]
    assert cookies[:session_token].present?
    assert cookies[:pending_authentication_token].blank?
    assert_includes response.headers["Set-Cookie"].to_s.downcase, "httponly"
    assert_includes response.headers["Set-Cookie"].to_s.downcase, "samesite=lax"

    get api_v1_identity_url
    assert_response :success
  end

  test "an invalid code is rejected" do
    request_code

    post api_v1_session_magic_link_url, params: { code: "WRONG1" }, headers: WEBSITE_HEADERS, as: :json
    assert_response :unprocessable_entity
    assert cookies[:session_token].blank?
  end

  test "a code without a pending email is rejected" do
    magic_link = @identity.magic_links.create!

    post api_v1_session_magic_link_url, params: { code: magic_link.code }, headers: WEBSITE_HEADERS, as: :json
    assert_response :unprocessable_entity
    assert MagicLink.exists?(magic_link.id)
  end

  test "a code for another email is rejected" do
    request_code
    other = Identity.create!(email: "other@#{SecureRandom.hex}.com").magic_links.create!

    assert_no_difference "Session.count" do
      post api_v1_session_magic_link_url, params: { code: other.code }, headers: WEBSITE_HEADERS, as: :json
    end
    assert_response :unprocessable_entity
  end

  test "requires the X-Requested-With header" do
    request_code

    post api_v1_session_magic_link_url, params: { code: @identity.magic_links.last.code }, as: :json
    assert_response :forbidden
    assert cookies[:session_token].blank?
  end

  private
    def request_code
      post api_v1_session_url, params: { email: @identity.email }, headers: WEBSITE_HEADERS, as: :json
      assert_response :created
    end
end
