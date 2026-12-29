# Platform-wide completion usage for staff (admin stats page and API).
class Completion::Report
  attr_reader :beginning_of_day

  def initialize(at: Time.current)
    @beginning_of_day = at.beginning_of_day
  end

  def accounts_count
    Account.count
  end

  def completions_count
    Completion.count
  end

  def platform_usage
    Completion.platform.usage_summary
  end

  def platform_today_usage
    Completion.platform.where("created_at >= ?", beginning_of_day).usage_summary
  end

  def byok_usage
    Completion.byok.usage_summary
  end

  def providers
    totals = Completion.group(:provider).count
    today = Completion.where("created_at >= ?", beginning_of_day).group(:provider).count
    usage = Completion.usage_summary_by(:provider)

    Completion::PROVIDERS.map do |provider|
      provider_usage = usage[provider] || Completion.empty_usage_summary
      {
        name: provider,
        platform: provider == Completion::PLATFORM_PROVIDER,
        total_completions: totals[provider] || 0,
        today_completions: today[provider] || 0,
        total_tokens: provider_usage[:total_tokens],
        cost_cny: provider_usage[:cost_cny]
      }
    end.sort_by { |p| -p[:total_completions] }
  end

  def personal_accounts
    accounts = Account.where(personal: true)
    completions = Completion.where(account_id: accounts.ids)

    totals = completions.group(:account_id).count
    today = completions.where("created_at >= ?", beginning_of_day).group(:account_id).count
    usage = completions.platform.usage_summary_by(:account_id)

    accounts.map do |account|
      account_usage = usage[account.id] || Completion.empty_usage_summary
      {
        name: account.name,
        slug: account.slug,
        total_completions: totals[account.id] || 0,
        today_completions: today[account.id] || 0,
        cost_cny: account_usage[:cost_cny]
      }
    end.sort_by { |a| [ -a[:cost_cny], -a[:total_completions] ] }
  end

  def as_json(*)
    {
      accounts_count: accounts_count,
      completions_count: completions_count,
      currency: "CNY",
      platform: platform_usage,
      platform_today: platform_today_usage,
      byok: byok_usage,
      providers: providers,
      personal_accounts: personal_accounts
    }
  end
end
