# Base controller for Mission Control Jobs (/admin/jobs), authenticated by the
# website's signed `session_token` cookie (staff identities only).
class MissionControlController < ActionController::Base
  include Authentication::SessionCookie

  before_action :require_staff_session

  private
    def require_staff_session
      Current.session = find_session_by_cookie

      if Current.session.nil?
        redirect_to "#{Rails.application.config.x.website_url}/login", allow_other_host: true
      elsif !Current.identity&.staff?
        head :forbidden
      end
    end
end
