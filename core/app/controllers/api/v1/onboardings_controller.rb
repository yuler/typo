# Creates the signed-in identity's personal account (first sign-in).
class Api::V1::OnboardingsController < Api::V1::BaseController
  skip_account_scope

  def create
    if personal_account = Current.identity.personal_account
      render json: { error: "Already onboarded", account: account_json(personal_account) }, status: :conflict
    else
      signup = Signup.new(signup_params.merge(identity: Current.identity))

      if signup.create_personal_account
        render json: account_json(signup.account), status: :created
      else
        render json: { errors: signup.errors.to_hash }, status: :unprocessable_entity
      end
    end
  end

  private
    def signup_params
      params.expect(signup: [ :username, :nickname ])
    end

    def account_json(account)
      account.as_json(only: %i[ id name slug personal active ])
    end
end
