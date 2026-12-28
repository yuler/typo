class Api::V1::Admin::StatsController < Api::V1::BaseController
  skip_account_scope
  before_action :ensure_staff

  def show
    render json: Completion::Report.new
  end
end
