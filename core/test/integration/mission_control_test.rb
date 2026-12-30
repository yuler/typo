require "test_helper"

# Mission Control Jobs uses its built-in HTTP Basic auth (MISSION_CONTROL_USER / MISSION_CONTROL_PASSWORD;
# test.rb sets jobs / secret).
class MissionControlTest < ActionDispatch::IntegrationTest
  test "requires HTTP Basic credentials" do
    get "/admin/jobs"
    assert_response :unauthorized
  end

  test "rejects wrong credentials" do
    get "/admin/jobs", headers: basic_auth("jobs", "wrong")
    assert_response :unauthorized
  end

  test "opens with the configured credentials and serves assets under /admin/jobs/assets" do
    get "/admin/jobs", headers: basic_auth("jobs", "secret")
    follow_redirect! while response.redirect?
    assert_response :success

    asset_path = response.body[%r{/admin/jobs/assets/mission_control/jobs/[^"']+}]
    assert asset_path.present?, "expected Mission Control stylesheet under /admin/jobs/assets/"

    get asset_path
    assert_response :success
  end

  test "stays closed when no credentials are configured" do
    user, password = MissionControl::Jobs.http_basic_auth_user, MissionControl::Jobs.http_basic_auth_password
    MissionControl::Jobs.http_basic_auth_user = MissionControl::Jobs.http_basic_auth_password = nil

    get "/admin/jobs", headers: basic_auth("", "")
    assert_response :unauthorized
  ensure
    MissionControl::Jobs.http_basic_auth_user, MissionControl::Jobs.http_basic_auth_password = user, password
  end

  private
    def basic_auth(user, password)
      { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials(user, password) }
    end
end
