# Platform-wide completion usage for staff (admin stats page and API).
class Completion::Report
  DAY_GROUP_SQL = Arel.sql("date(created_at)")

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

  def platform_daily
    rows = Completion.platform
      .group(DAY_GROUP_SQL)
      .order(DAY_GROUP_SQL)
      .pluck(
        DAY_GROUP_SQL,
        Arel.sql("COUNT(*)"),
        Arel.sql("COALESCE(SUM(cost_usd), 0)"),
        Arel.sql("COALESCE(SUM(input_tokens), 0)"),
        Arel.sql("COALESCE(SUM(output_tokens), 0)"),
        Arel.sql("COALESCE(SUM(cached_tokens), 0)")
      )

    rows.map do |date, completions, cost_usd, input_tokens, output_tokens, cached_tokens|
      input = input_tokens.to_i
      output = output_tokens.to_i
      cached = cached_tokens.to_i

      {
        date: date,
        completions: completions.to_i,
        input_tokens: input,
        output_tokens: output,
        cached_tokens: cached,
        total_tokens: input + output + cached,
        cost_cny: Completion.usd_to_cny(cost_usd)
      }
    end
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
      platform_daily: platform_daily,
      personal_accounts: personal_accounts
    }
  end
end
