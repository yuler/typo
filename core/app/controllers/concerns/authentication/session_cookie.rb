# Shared by the HTML app (Authentication) and the JSON API (ApiAuthentication):
# the signed, httpOnly `session_token` cookie that backs browser sessions.
module Authentication::SessionCookie
  extend ActiveSupport::Concern

  private
    def find_session_by_cookie
      Session.find_signed(cookies.signed[:session_token])
    end

    def start_new_session_for(identity)
      identity.sessions.create!(user_agent: request.user_agent, ip_address: request.remote_ip).tap do |session|
        set_current_session session
      end
    end

    def set_current_session(session)
      Current.session = session
      cookies.signed.permanent[:session_token] = {
        value: session.signed_id, httponly: true, same_site: :lax, secure: Rails.env.production?
      }
    end

    def terminate_session
      Current.session&.destroy
      cookies.delete(:session_token)
    end
end
