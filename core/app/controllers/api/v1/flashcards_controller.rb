class Api::V1::FlashcardsController < Api::V1::BaseController
  before_action :set_flashcard, only: %i[ show review destroy ]

  def index
    flashcards = Current.user.flashcards
      .then { |scope| params[:status].present? ? scope.where(status: params[:status]) : scope }
      .for_category(params[:category])
      .for_language(params[:language])
      .ordered

    set_page_and_extract_portion_from(flashcards)
  end

  def daily
    flashcards = Current.user.flashcards.for_language(params[:language])

    @flashcards = flashcards.daily_deck(limit: params[:limit].presence || Flashcard::DAILY_LIMIT)
    @meta = {
      active_count: flashcards.active.count,
      mastered_count: flashcards.mastered.count,
      reviewed_today_count: flashcards.reviewed_today.count,
      pending_completions_count: Current.user.completions.pending_distillation.count
    }
  end

  def show
  end

  def review
    decision = params[:decision].presence || request.request_parameters["action"]

    unless Flashcard::REVIEW_ACTIONS.include?(decision.to_s)
      return render json: { error: "Decision must be one of: #{Flashcard::REVIEW_ACTIONS.join(', ')}" }, status: :unprocessable_entity
    end

    @flashcard.review!(decision)
    render :show, status: :ok
  end

  def destroy
    @flashcard.destroy!
    head :no_content
  end

  private
    def set_flashcard
      @flashcard = Current.user.flashcards.find(params[:id])
    end
end
