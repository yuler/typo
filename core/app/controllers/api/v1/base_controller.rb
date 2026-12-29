# No `protect_from_forgery` here: ActionController::API has no authenticity tokens.
# Cookie-authenticated (website) requests are guarded by ApiAuthentication#verify_same_origin_request.
class Api::V1::BaseController < ActionController::API
  include ActionController::Cookies
  include ApiAuthentication
  include Authorization
  include CurrentRequest
  include GearedPagination::Controller

  # Bump when shipping a release that must block older desktop clients.
  # TODO: Move to a global position — web also needs this to display available release versions.
  MINIMUM_DESKTOP_VERSION = "1.6.0"

  before_action :require_supported_desktop_version

  rescue_from ActiveRecord::RecordNotFound do |exception|
    render json: { error: exception.message }, status: :not_found
  end

  rescue_from ActionController::ParameterMissing do |exception|
    render json: { error: exception.message }, status: :bad_request
  end

  private
    # Authorization#ensure_can_access_account relies on `respond_to`, which API controllers lack.
    def ensure_can_access_account
      json_request_forbidden unless Current.account.active? && Current.user&.active?
    end

    def require_supported_desktop_version
      version = desktop_client_version
      return if version.blank?

      if Gem::Version.new(version) < Gem::Version.new(MINIMUM_DESKTOP_VERSION)
        render json: {
          error: "Upgrade required",
          minimum_version: MINIMUM_DESKTOP_VERSION
        }, status: :upgrade_required
      end
    end

    def desktop_client_version
      request.user_agent&.match(/Typo Desktop\/(\d+\.\d+\.\d+)/)&.[](1)
    end
end
