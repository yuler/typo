class Admin::StatsController < AdminController
  def show
    @accounts_count = Account.count
    @completions_count = Completion.count

    beginning_of_day = Time.current.beginning_of_day

    @platform_usage = Completion.platform.usage_summary
    @platform_today_usage = Completion.platform.where("created_at >= ?", beginning_of_day).usage_summary
    @byok_usage = Completion.byok.usage_summary

    provider_totals = Completion.group(:provider).count
    provider_today = Completion.where("created_at >= ?", beginning_of_day).group(:provider).count
    provider_usage = Completion.usage_summary_by(:provider)

    @providers = Completion::PROVIDERS.map do |provider|
      usage = provider_usage[provider] || Completion.empty_usage_summary
      {
        name: provider,
        platform: provider == Completion::PLATFORM_PROVIDER,
        total_completions: provider_totals[provider] || 0,
        today_completions: provider_today[provider] || 0,
        total_tokens: usage[:total_tokens],
        cost_cny: usage[:cost_cny]
      }
    end.sort_by { |p| -p[:total_completions] }

    accounts = Account.where(personal: true)

    total_counts = Completion.where(account_id: accounts.ids).group(:account_id).count
    today_counts = Completion.where(account_id: accounts.ids).where("created_at >= ?", beginning_of_day).group(:account_id).count
    account_platform_usage = Completion.platform.where(account_id: accounts.ids).usage_summary_by(:account_id)

    @personal_accounts = accounts.map do |account|
      usage = account_platform_usage[account.id] || Completion.empty_usage_summary
      {
        name: account.name,
        total_completions: total_counts[account.id] || 0,
        today_completions: today_counts[account.id] || 0,
        cost_cny: usage[:cost_cny]
      }
    end.sort_by { |a| [ -a[:cost_cny], -a[:total_completions] ] }
  end
end
