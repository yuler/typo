# Redeems a sign-in code: starts a session and sets the `session_token` cookie.
class Api::V1::Sessions::MagicLinksController < Api::V1::BaseController
  include Authentication::PendingAuthentication

  skip_account_scope
  allow_unauthenticated_access
  require_same_origin_request

  rate_limit to: 10, within: 15.minutes, only: :create, with: -> { render json: { error: "Try again in 15 minutes." }, status: :too_many_requests }

  before_action :ensure_that_email_pending_authentication_exists

  def create
    if magic_link = MagicLink.consume(code)
      authenticate magic_link
    else
      render json: { error: "Invalid code" }, status: :unprocessable_entity
    end
  end

  private
    def ensure_that_email_pending_authentication_exists
      unless email_pending_authentication.present?
        render json: { error: "Enter your email address to sign in." }, status: :unprocessable_entity
      end
    end

    def code
      params.expect(:code)
    end

    def authenticate(magic_link)
      if ActiveSupport::SecurityUtils.secure_compare(email_pending_authentication, magic_link.identity.email)
        clear_pending_authentication_token
        start_new_session_for magic_link.identity
        @identity = magic_link.identity
        render "api/v1/identities/show", status: :created
      else
        clear_pending_authentication_token
        render json: { error: "Something went wrong. Please try again." }, status: :unprocessable_entity
      end
    end
end
