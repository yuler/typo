Rails.application.config.before_initialize do
  # Core has no HTML app of its own (no ApplicationController); Mission Control only needs HTTP Basic auth.
  MissionControl::Jobs.base_controller_class = "ActionController::Base"
  MissionControl::Jobs.show_console_help = false
end
