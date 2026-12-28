module ApiAuthentication
  extend ActiveSupport::Concern

  included do
    before_action :require_authentication
    before_action :require_account
    helper_method :authenticated?

    etag { Current.identity.id if authenticated? }

    include ActionController::HttpAuthentication::Token::ControllerMethods
    include Authentication::SessionCookie
  end

  class_methods do
    # Note: Save this method temporarily for now.
    # def disallow_account_scope(**options)
    #   skip_before_action :require_account, **options
    #   before_action :redirect_accounted_request, **options
    # end

    def skip_account_scope(**options)
      skip_before_action :require_account, **options
    end

    def require_unauthenticated_access(**options)
      allow_unauthenticated_access(**options)
      before_action :redirect_authenticated_user, **options
    end

    def allow_unauthenticated_access(**options)
      skip_before_action :require_authentication, **options
      allow_unauthorized_access(**options)
    end

    # For unauthenticated browser actions that set cookies (e.g. signing in), which
    # need the same CSRF guard as cookie-authenticated requests.
    def require_same_origin_request(**options)
      before_action :verify_same_origin_request, **options
    end
  end

  private
    def authenticated?
      Current.identity.present?
    end

    def require_authentication
      authenticate_by_bearer_token || authenticate_by_query_token || authenticate_by_session_cookie || json_request_unauthorized
    end

    # Browser (website) requests authenticate with the signed `session_token` cookie.
    # Cookies ride along on cross-site requests, so state-changing cookie requests
    # must prove they came from our own JavaScript (see #verify_same_origin_request).
    def authenticate_by_session_cookie
      if session = find_session_by_cookie
        Current.session = session
        verify_same_origin_request
        true
      end
    end

    # CSRF guard for cookie-based requests: a cross-site form can't send a JSON body,
    # and a cross-site fetch can't add a custom header without a CORS preflight (no CORS here).
    def verify_same_origin_request
      unless request.get? || request.head? || same_origin_request?
        json_request_forbidden
      end
    end

    def same_origin_request?
      request.media_type == "application/json" && request.xhr?
    end

    def authenticate_by_bearer_token
      if request.authorization.to_s.include?("Bearer")
        if bearer_token_authenticatable_request?
          authenticate_or_request_with_http_token do |token|
            if session = Session.find_signed(token)
              Current.session = session
            elsif identity = Identity.find_by_permissable_access_token(token, method: request.method)
              Current.identity = identity
            end
          end
        else
          request_http_token_authentication
        end
      end
    end

    def bearer_token_authenticatable_request?
      request.format.json?
    end

    # NOTE: Query parameter tokens are convenient for testing but can be leaked via server logs
    # and browser history. Consider disabling this in production for sensitive applications.
    def authenticate_by_query_token
      if token = params[:token]
        if session = Session.find_signed(token)
          Current.session = session
        elsif identity = Identity.find_by_permissable_access_token(token, method: request.method)
          Current.identity = identity
        end
      end
    end

    def json_request_unauthorized
      render json: { error: "Unauthorized" }, status: :unauthorized
    end

    def require_account
      if Current.account
        # Ensure the authenticated identity is authorized to access the account from the URL slug
        if (user = Current.identity.users.find_by(account: Current.account))
          Current.user = user
        else
          json_request_forbidden
        end
      elsif request.env["typo.account_slug"].present?
        # A slug was provided in the URL but the account was not found by the middleware
        json_request_account_not_found
      elsif (personal_account = Current.identity&.personal_account)
        # Fallback to personal account ONLY if no slug was provided
        Current.account = personal_account
        Current.user = Current.identity.users.find_by(account: personal_account)
      else
        json_request_account_not_found
      end
    end

    def json_request_account_not_found
      render json: { error: "Account not found" }, status: :not_found
    end

    def json_request_forbidden
      render json: { error: "Forbidden" }, status: :forbidden
    end
end
