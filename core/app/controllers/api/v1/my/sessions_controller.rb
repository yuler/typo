# Every session (website, desktop, CLI) of the signed-in identity.
class Api::V1::My::SessionsController < Api::V1::BaseController
  skip_account_scope

  def index
    @sessions = Current.identity.sessions.order(created_at: :desc)
  end

  def destroy
    session = Current.identity.sessions.find(params[:id])

    if session == Current.session
      terminate_session
    else
      session.destroy
    end

    head :no_content
  end
end
