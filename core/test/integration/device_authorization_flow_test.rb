require "test_helper"

class DeviceAuthorizationFlowTest < ActionDispatch::IntegrationTest
  setup do
    @identity = Identity.find_or_create_by!(email: "test@example.com")
    @account = @identity.personal_account || Account.create!(name: "Test Account", personal: true)
    @user = User.find_or_create_by!(identity: @identity, account: @account) do |u|
      u.name = "Test User"
      u.role = "admin"
    end
  end

  test "full device authorization flow" do
    # 1. Initiate authorization
    post api_v1_device_authorization_url
    assert_response :success
    json = JSON.parse(response.body)
    device_code = json["device_code"]
    user_code = json["user_code"]
    assert device_code.present?
    assert user_code.present?

    # 2. Poll token (pending)
    post api_v1_device_token_url, params: { device_code: device_code }
    assert_response :bad_request
    assert_equal "authorization_pending", JSON.parse(response.body)["error"]

    # Wait for interval to satisfy rate limiting in tests
    travel 6.seconds

    # 3. User approves on the website (cookie session + JSON API)
    sign_in_with_cookie(@identity)

    get api_v1_device_authorization_url(user_code: user_code), headers: WEBSITE_HEADERS, as: :json
    assert_response :success

    patch api_v1_device_authorization_url(user_code: user_code), params: { decision: "approve" }, headers: WEBSITE_HEADERS, as: :json
    assert_response :success

    # 4. Poll token (success)
    post api_v1_device_token_url, params: { device_code: device_code }
    assert_response :success
    json = JSON.parse(response.body)
    access_token = json["access_token"]
    assert access_token.present?
    assert_equal @identity.id, json["identity"]["id"]

    # 5. Use access token for authenticated request
    get api_v1_test_private_url, headers: { "Authorization" => "Bearer #{access_token}" }
    assert_response :success
  end
end
