class Api::V1::SessionsController < Api::V1::BaseController
  include SessionIdentity
  include Authentication::PendingAuthentication

  skip_account_scope
  allow_unauthenticated_access only: :create
  require_same_origin_request only: :create

  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { render json: { error: "Too many attempts. Try again later." }, status: :too_many_requests }

  def show
    render_session_identity
  end

  # Sends a sign-in code to the email (signing up unknown emails) and remembers the
  # email in the pending authentication cookie; redeem it via POST /api/v1/session/magic_link.
  def create
    signup = Signup.new(email: email)

    if signup.valid?(:identity_creation)
      magic_link = signup.create_identity
      set_pending_authentication_token magic_link
      serve_development_magic_link magic_link
      render json: { email: magic_link.identity.email }, status: :created
    else
      render json: { error: "Invalid email address" }, status: :unprocessable_entity
    end
  end

  def destroy
    terminate_session
    head :no_content
  end

  private
    def email
      params.expect(:email).to_s.strip
    end

    def serve_development_magic_link(magic_link)
      response.set_header("X-Magic-Link-Code", magic_link.code) if Rails.env.development?
    end
end
