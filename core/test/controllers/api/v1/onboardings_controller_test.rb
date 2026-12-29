require "test_helper"

class Api::V1::OnboardingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @identity = Identity.create!(email: "new@#{SecureRandom.hex}.com")
    sign_in_with_cookie(@identity)
  end

  test "creates the personal account" do
    assert_difference "Account.count", 1 do
      post api_v1_onboarding_url, params: { signup: { username: "Newbie", nickname: "Newbie" } }, headers: WEBSITE_HEADERS, as: :json
    end

    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "newbie", json["slug"]
    assert_equal true, json["personal"]
    assert_equal @identity.reload.personal_account.id, json["id"]
  end

  test "returns validation errors" do
    post api_v1_onboarding_url, params: { signup: { username: "docs", nickname: "Docs" } }, headers: WEBSITE_HEADERS, as: :json

    assert_response :unprocessable_entity
    assert_includes JSON.parse(response.body).dig("errors", "username"), "is reserved"
  end

  test "conflicts when already onboarded" do
    post api_v1_onboarding_url, params: { signup: { username: "first", nickname: "First" } }, headers: WEBSITE_HEADERS, as: :json

    assert_no_difference "Account.count" do
      post api_v1_onboarding_url, params: { signup: { username: "second", nickname: "Second" } }, headers: WEBSITE_HEADERS, as: :json
    end
    assert_response :conflict
    assert_equal "first", JSON.parse(response.body).dig("account", "slug")
  end

  test "requires the X-Requested-With header" do
    assert_no_difference "Account.count" do
      post api_v1_onboarding_url, params: { signup: { username: "newbie", nickname: "Newbie" } }, as: :json
    end
    assert_response :forbidden
  end

  test "returns 401 when unauthenticated" do
    delete api_v1_session_url, headers: WEBSITE_HEADERS, as: :json

    post api_v1_onboarding_url, params: { signup: { username: "newbie", nickname: "Newbie" } }, headers: WEBSITE_HEADERS, as: :json
    assert_response :unauthorized
  end
end
