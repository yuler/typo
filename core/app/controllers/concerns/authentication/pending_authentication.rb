# The short-lived signed cookie that remembers which email a magic-link code was sent to,
# so the code can only be redeemed by the browser that requested it.
module Authentication::PendingAuthentication
  extend ActiveSupport::Concern

  private
    def set_pending_authentication_token(magic_link)
      cookies[:pending_authentication_token] = {
        value: pending_authentication_token_verifier.generate(magic_link.identity.email, expires_at: magic_link.expires_at),
        httponly: true,
        same_site: :lax,
        secure: Rails.env.production?,
        expires: magic_link.expires_at
      }
    end

    def email_pending_authentication
      pending_authentication_token_verifier.verified(pending_authentication_token)
    end

    def pending_authentication_token_verifier
      Rails.application.message_verifier(:pending_authentication)
    end

    def pending_authentication_token
      cookies[:pending_authentication_token]
    end

    def clear_pending_authentication_token
      cookies.delete(:pending_authentication_token)
    end
end
