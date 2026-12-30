require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Typo
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks rails_ext])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    config.generators do |g|
      g.orm :active_record, primary_key_type: :uuid
    end

    # Mission Control Jobs (/admin/jobs) is the only Propshaft user in core. Scoping its
    # assets under /admin/jobs/assets avoids colliding with website's /assets/* on typo.yuler.cc.
    config.assets.prefix = "/admin/jobs/assets"

    # Mission Control Jobs (/admin/jobs) uses its built-in HTTP Basic auth.
    # Without both values it stays closed (401). Falls back to credentials `mission_control.http_basic_auth_*`.
    config.mission_control.jobs.http_basic_auth_user = ENV["MISSION_CONTROL_USER"].presence
    config.mission_control.jobs.http_basic_auth_password = ENV["MISSION_CONTROL_PASSWORD"].presence
  end
end
