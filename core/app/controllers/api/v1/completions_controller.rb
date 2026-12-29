class Api::V1::CompletionsController < Api::V1::BaseController
  allow_unauthenticated_access only: :create
  skip_account_scope only: :create

  before_action :require_scoped_account, only: :create, if: -> { request.env["typo.account_slug"].present? }
  before_action :validate_params!, only: :create
  before_action :check_rate_limit, only: :create

  def index
    completions = Completion.where(account: Current.account).ordered
    set_page_and_extract_portion_from(completions)
  end

  def destroy
    completion = Completion.where(account: Current.account).find(params[:id])
    completion.destroy!
    head :no_content
  end

  def create
    if authenticated?
      account = Current.account || Current.identity.personal_account
      user = Current.user || Current.identity.users.find_by(account: account)
    end

    completion = Completion.create!(
      {
        account: account,
        user: user,
        prompt: @ai_completion.prompt,
        input: @ai_completion.text,
        status: "pending",
        prompt_key: params[:prompt_key].presence
      }.compact
    )

    result = @ai_completion.perform

    if result && result.status == "success"
      CompletionPersistenceJob.perform_later(
        completion,
        output: result.content,
        model: result.model_id,
        tokens: result.tokens&.to_h,
        cost_usd: result.cost_usd,
        duration_ms: result.duration_ms,
        status: result.status
      )
    end

    render json: { result: result.content }, status: :ok
  end

  private
    # `create` stays open on /api/v1/completions, but an account-scoped path
    # (/api/v1/accounts/:slug/completions) needs an active member of that account.
    def require_scoped_account
      authenticate_by_bearer_token || authenticate_by_query_token || json_request_unauthorized
      return if performed?

      require_account
      ensure_can_access_account unless performed?
    end

    def validate_params!
      @ai_completion = Ai::Completion.new(text: params[:text], prompt: params[:prompt])
      if @ai_completion.invalid?
        render json: { error: @ai_completion.errors.full_messages.to_sentence }, status: :unprocessable_entity
      end
    end

    def check_rate_limit
      authenticate_by_bearer_token || authenticate_by_query_token
      return if authenticated?

      ip = request.remote_ip
      key = "rate_limit:v1_completions:#{ip}"

      Rails.cache.write(key, 0, expires_in: 15.minutes, unless_exist: true)
      count = Rails.cache.increment(key)

      Rails.logger.info({ tag: "Api::V1::CompletionsController", ip: ip, count: count, key: key }.to_json)

      if count > 5
        render json: { error: "Rate limit exceeded. Please try again in 15 minutes." }, status: :too_many_requests
      end
    end
end
