require "test_helper"

class Api::V1::Devices::AuthorizationsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @identity = Identity.create!(email: "device@#{SecureRandom.hex}.com")
    @authorization = Device::Authorization.create!
  end

  test "should create device authorization" do
    assert_difference("Device::Authorization.count") do
      post api_v1_device_authorization_url
    end

    assert_response :success
    json = JSON.parse(response.body)
    assert_includes json.keys, "device_code"
    assert_includes json.keys, "user_code"
    assert_includes json.keys, "expires_in"
    assert_includes json.keys, "interval"
    assert_equal "https://typo.example.com/device?code=#{json["user_code"]}", json["verification_uri"]
  end

  test "show looks up a code" do
    sign_in_with_cookie(@identity)

    get api_v1_device_authorization_url(user_code: @authorization.user_code.downcase)
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @authorization.user_code, json["user_code"]
    assert_equal "pending", json["status"]
  end

  test "show reports expired codes" do
    sign_in_with_cookie(@identity)
    @authorization.update!(expires_at: 1.minute.ago)

    get api_v1_device_authorization_url(user_code: @authorization.user_code)
    assert_equal "expired", JSON.parse(response.body)["status"]
  end

  test "show returns 404 for an unknown code" do
    sign_in_with_cookie(@identity)

    get api_v1_device_authorization_url(user_code: "NOPE-NOPE")
    assert_response :not_found
  end

  test "show returns 401 when unauthenticated" do
    get api_v1_device_authorization_url(user_code: @authorization.user_code)
    assert_response :unauthorized
  end

  test "approve assigns the identity" do
    sign_in_with_cookie(@identity)

    patch api_v1_device_authorization_url(user_code: @authorization.user_code), params: { decision: "approve" }, headers: WEBSITE_HEADERS, as: :json
    assert_response :success
    assert_equal "approved", JSON.parse(response.body)["status"]
    assert_equal @identity, @authorization.reload.identity
  end

  test "deny marks the authorization denied" do
    sign_in_with_cookie(@identity)

    patch api_v1_device_authorization_url(user_code: @authorization.user_code), params: { decision: "deny" }, headers: WEBSITE_HEADERS, as: :json
    assert_response :success
    assert_equal "denied", @authorization.reload.status
  end

  test "rejects decisions on codes that are no longer pending" do
    sign_in_with_cookie(@identity)
    @authorization.update!(status: "denied")

    patch api_v1_device_authorization_url(user_code: @authorization.user_code), params: { decision: "approve" }, headers: WEBSITE_HEADERS, as: :json
    assert_response :unprocessable_entity
    assert_equal "denied", @authorization.reload.status
  end

  test "rejects unknown decisions" do
    sign_in_with_cookie(@identity)

    patch api_v1_device_authorization_url(user_code: @authorization.user_code), params: { decision: "maybe" }, headers: WEBSITE_HEADERS, as: :json
    assert_response :unprocessable_entity
    assert_equal "pending", @authorization.reload.status
  end

  test "cookie-authenticated approval requires the X-Requested-With header" do
    sign_in_with_cookie(@identity)

    patch api_v1_device_authorization_url(user_code: @authorization.user_code), params: { decision: "approve" }, as: :json
    assert_response :forbidden
    assert_equal "pending", @authorization.reload.status
  end

  test "bearer-authenticated approval does not need the header" do
    session = @identity.sessions.create!

    patch api_v1_device_authorization_url(user_code: @authorization.user_code), params: { decision: "approve" },
      headers: { "Authorization" => "Bearer #{session.signed_id}" }, as: :json
    assert_response :success
  end
end
