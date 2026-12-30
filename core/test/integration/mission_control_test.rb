require "test_helper"

# Mission Control Jobs (/admin/jobs) is gated by the website's signed `session_token` cookie
# (staff identities only).
class MissionControlTest < ActionDispatch::IntegrationTest
  test "redirects unauthenticated requests to website login" do
    get "/admin/jobs"
    assert_redirected_to "https://typo.example.com/login"
  end

  test "forbids non-staff identities" do
    sign_in_with_cookie(Identity.create!(email: "user@#{SecureRandom.hex}.com"))

    get "/admin/jobs"
    assert_response :forbidden
  end

  test "opens for staff identities and serves assets under /admin/jobs/assets" do
    sign_in_with_cookie(Identity.create!(email: "staff@#{SecureRandom.hex}.com", staff: true))

    get "/admin/jobs"
    follow_redirect! while response.redirect?
    assert_response :success

    asset_path = response.body[%r{/admin/jobs/assets/mission_control/jobs/[^"']+}]
    assert asset_path.present?, "expected Mission Control stylesheet under /admin/jobs/assets/"

    get asset_path
    assert_response :success
  end
end
