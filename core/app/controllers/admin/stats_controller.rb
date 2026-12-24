class Admin::StatsController < AdminController
  def show
    @accounts_count = Account.count
    @completions_count = Completion.count

    beginning_of_day = Time.current.beginning_of_day

    provider_totals = Completion.group(:provider).count
    provider_today = Completion.where("created_at >= ?", beginning_of_day).group(:provider).count
    @providers = Completion::PROVIDERS.map do |provider|
      {
        name: provider,
        total_completions: provider_totals[provider] || 0,
        today_completions: provider_today[provider] || 0
      }
    end.sort_by { |p| -p[:total_completions] }

    accounts = Account.where(personal: true)

    total_counts = Completion.where(account_id: accounts.ids).group(:account_id).count
    today_counts = Completion.where(account_id: accounts.ids).where("created_at >= ?", beginning_of_day).group(:account_id).count

    @personal_accounts = accounts.map do |account|
      {
        name: account.name,
        total_completions: total_counts[account.id] || 0,
        today_completions: today_counts[account.id] || 0
      }
    end.sort_by { |a| -a[:total_completions] }
  end
end
