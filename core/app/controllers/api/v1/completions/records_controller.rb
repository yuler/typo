class Api::V1::Completions::RecordsController < Api::V1::BaseController
  def create
    completion = Completion.new(record_params)
    completion.account = Current.account
    completion.user = Current.user
    completion.prompt_key = params[:prompt_key].presence || "/default"
    completion.status = params[:status].presence || "success"

    if completion.save
      render json: { id: completion.id }, status: :created
    else
      render json: { error: completion.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  private
    def record_params
      params.permit(:input, :output, :prompt, :provider, :model, :duration_ms, tokens: {})
    end
end
