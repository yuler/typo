require "test_helper"

# Core serves no pages; old Rails page URLs permanently redirect to the website.
class WebsiteRedirectsTest < ActionDispatch::IntegrationTest
  WEBSITE = "https://typo.example.com"

  {
    "/" => "/login",
    "/session" => "/login",
    "/session/new" => "/login",
    "/session/magic_link" => "/login",
    "/session/menu" => "/login",
    "/dashboard" => "/login",
    "/my/sessions" => "/login",
    "/onboarding/new" => "/onboarding",
    "/admin" => "/admin",
    "/admin/stats" => "/admin",
    "/device/authorization" => "/device",
    "/device/authorization/ABCD-1234" => "/device?code=ABCD-1234",
    "/device/authorization?user_code=ABCD-1234" => "/device?code=ABCD-1234",
    "/acme-1234" => "/acme-1234",
    "/acme-1234/" => "/acme-1234",
    "/acme-1234/my/sessions" => "/acme-1234/sessions",
    "/acme-1234/session/menu" => "/acme-1234",
    "/acme-1234/anything/else.json" => "/acme-1234"
  }.each do |path, target|
    test "GET #{path} redirects to the website at #{target}" do
      get path
      assert_response :moved_permanently
      assert_equal "#{WEBSITE}#{target}", response.location
    end
  end

  test "API, health check and Mission Control are not redirected" do
    get "/up"
    assert_response :success

    get api_v1_test_public_url
    assert_response :success

    get "/api/v1/accounts/acme-1234/test/private", as: :json
    assert_response :unauthorized

    get "/admin/jobs"
    assert_response :found
    assert_equal "#{WEBSITE}/login", response.location
  end

  test "non-GET requests to old page URLs are not redirected" do
    post "/session", params: { email: "someone@example.com" }
    assert_response :not_found
  end
end
