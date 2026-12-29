class Admin::StatsController < AdminController
  def show
    report = Completion::Report.new

    @accounts_count = report.accounts_count
    @completions_count = report.completions_count
    @platform_usage = report.platform_usage
    @platform_today_usage = report.platform_today_usage
    @byok_usage = report.byok_usage
    @providers = report.providers
    @personal_accounts = report.personal_accounts
  end
end
