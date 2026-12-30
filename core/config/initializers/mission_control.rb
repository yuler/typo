Rails.application.config.before_initialize do
  MissionControl::Jobs.base_controller_class = "MissionControlController"
  MissionControl::Jobs.http_basic_auth_enabled = false
  MissionControl::Jobs.show_console_help = false
end
