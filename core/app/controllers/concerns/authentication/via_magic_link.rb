module Authentication::ViaMagicLink
  extend ActiveSupport::Concern

  include Authentication::PendingAuthentication

  included do
    after_action :ensure_development_magic_link_not_leaked
  end

  private
    def ensure_development_magic_link_not_leaked
      unless Rails.env.development?
        raise "Leaking magic link via flash in #{Rails.env}?" if flash[:magic_link_code].present?
      end
    end

    def redirect_to_session_magic_link(magic_link, return_to: nil)
      serve_development_magic_link(magic_link)
      set_pending_authentication_token(magic_link)
      session[:return_to_after_authenticating] = return_to if return_to

      respond_to do |format|
        format.html { redirect_to main_app.session_magic_link_url(script_name: nil) }
        format.json { render json: { pending_authentication_token: pending_authentication_token }, status: :created }
      end
    end

    def serve_development_magic_link(magic_link)
      if Rails.env.development? && magic_link.present?
        flash[:magic_link_code] = magic_link.code
        response.set_header("X-Magic-Link-Code", magic_link.code)
      end
    end
end
