class Api::V1::StatsController < Api::V1::BaseController
  def show
    completions = Current.account.completions
    platform = completions.platform.usage_summary
    byok = completions.byok.usage_summary
    total = completions.usage_summary

    render json: {
      completions: completions.count,
      slash_prompts: Current.account.slash_prompts.count,
      flashcards: Current.user.flashcards.active.count,
      ai: {
        currency: "CNY",
        exchange_rate: Completion.usd_to_cny_rate,
        total: total,
        platform: platform,
        byok: byok
      }
    }
  end
end
