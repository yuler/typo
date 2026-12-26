class Api::V1::ReviewCardsController < Api::V1::BaseController
  def index
    cards = Current.account.review_cards
      .then { |scope| params[:status].present? ? scope.where(status: params[:status]) : scope }
      .for_category(params[:category])
      .ordered

    set_page_and_extract_portion_from(cards)
  end

  def daily
    limit = params[:limit].presence || ReviewCard::DAILY_LIMIT
    @cards = Current.account.review_cards.daily_deck(limit: limit)
    @meta = {
      active_count: Current.account.review_cards.active.count,
      mastered_count: Current.account.review_cards.mastered.count,
      reviewed_today_count: Current.account.review_cards.reviewed_today.count,
      pending_completions_count: Completion.where(account: Current.account)
        .pending_distillation
        .where.not(prompt_key: ReviewCard::Distillation::SKIPPED_PROMPT_KEYS)
        .count
    }
  end

  def show
    @review_card = Current.account.review_cards.find(params[:id])
  end

  def create
    @review_card = Current.account.review_cards.new(review_card_params)
    @review_card.user = Current.user

    if @review_card.save
      render :show, status: :created
    else
      render json: { error: @review_card.errors.full_messages.to_sentence }, status: :unprocessable_entity
    end
  end

  def review
    @review_card = Current.account.review_cards.find(params[:id])
    decision = params[:decision].presence || request.request_parameters["action"]

    unless ReviewCard::REVIEW_ACTIONS.include?(decision.to_s)
      return render json: { error: "Decision must be one of: #{ReviewCard::REVIEW_ACTIONS.join(', ')}" }, status: :unprocessable_entity
    end

    @review_card.review!(decision)
    render :show, status: :ok
  end

  def distill
    if params[:text].present?
      result = ReviewCard::Distillation.refine_and_distill!(
        account: Current.account,
        user: Current.user,
        text: params[:text],
        prompt: params[:prompt],
        prompt_key: params[:prompt_key]
      )

      if result[:error]
        return render json: { error: result[:error] }, status: :unprocessable_entity
      end

      @refined_text = result[:refined_text]
      @completion_id = result[:completion].id
      @cards = result[:cards]
      render :refine_distill, status: :ok
    elsif ActiveModel::Type::Boolean.new.cast(params[:async])
      ReviewCardDistillationJob.perform_later(
        Current.account,
        batch_size: (params[:batch_size].presence || ReviewCard::Distillation::DEFAULT_BATCH_SIZE).to_i
      )
      render json: { status: "enqueued" }, status: :accepted
    else
      result = ReviewCard::Distillation.distill_account!(
        Current.account,
        batch_size: (params[:batch_size].presence || ReviewCard::Distillation::DEFAULT_BATCH_SIZE).to_i,
        max_cards: (params[:max_cards].presence || ReviewCard::DAILY_LIMIT).to_i
      )

      @processed_completions = result[:processed_completions]
      @skipped_completions = result[:skipped_completions]
      @cards = result[:cards]
      render :distill, status: :ok
    end
  end

  def destroy
    card = Current.account.review_cards.find(params[:id])
    card.destroy!
    head :no_content
  end

  private
    def review_card_params
      params.permit(:category, :front, :back, :explanation, :widget_snippet, :fingerprint)
    end
end
