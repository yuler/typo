# The signed-in identity and the accounts it belongs to (for the website account switcher).
class Api::V1::IdentitiesController < Api::V1::BaseController
  skip_account_scope

  def show
    @identity = Current.identity
  end
end
