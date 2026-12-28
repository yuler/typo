class DashboardsController < ApplicationController
  def show
    @sessions = Current.identity.sessions.order(created_at: :desc)
    completions = Current.account.completions
    @total_completions = completions.count
    @total_slash_prompts = Current.account.slash_prompts.count
    @platform_usage = completions.platform.usage_summary
    @byok_usage = completions.byok.usage_summary
  end
end
