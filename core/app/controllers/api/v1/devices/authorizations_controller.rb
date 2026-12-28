class Api::V1::Devices::AuthorizationsController < Api::V1::BaseController
  skip_account_scope
  allow_unauthenticated_access only: :create

  rate_limit to: 10, within: 3.minutes, only: :create

  before_action :set_device_authorization, only: %i[ show update ]

  # CLI: starts the device flow. The user approves it on the website at `verification_uri`.
  def create
    authorization = Device::Authorization.create!
    render json: {
      device_code: authorization.device_code,
      user_code: authorization.user_code,
      verification_uri: verification_uri_for(authorization),
      expires_in: (authorization.expires_at - Time.current).to_i,
      interval: Device::Authorization::POLLING_INTERVAL
    }
  end

  # Website: looks up the code the user typed (or followed from `verification_uri`).
  def show
    render_device_authorization
  end

  # Website: `{ "decision": "approve" | "deny" }`.
  def update
    decided = case params[:decision]
    when "approve" then @device_authorization.approve(Current.identity)
    when "deny" then @device_authorization.deny
    else
      return render json: { error: "Decision must be approve or deny" }, status: :unprocessable_entity
    end

    if decided
      render_device_authorization
    else
      render json: { error: "Authorization is no longer pending", status: @device_authorization.display_status }, status: :unprocessable_entity
    end
  end

  private
    def set_device_authorization
      @device_authorization = Device::Authorization.find_by!(user_code: params[:user_code].to_s.strip.upcase)
    end

    def render_device_authorization
      render json: {
        user_code: @device_authorization.user_code,
        status: @device_authorization.display_status,
        expires_at: @device_authorization.expires_at
      }
    end

    def verification_uri_for(authorization)
      "#{Rails.application.config.x.website_url}/device?#{{ code: authorization.user_code }.to_query}"
    end
end
