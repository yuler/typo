class Api::V1::StatsController < Api::V1::BaseController
  def show
    render json: {
      completions: Current.account.completions.count,
      slash_prompts: Current.account.slash_prompts.count,
      review_cards: Current.account.review_cards.active.count
    }
  end
end
