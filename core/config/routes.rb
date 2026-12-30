Rails.application.routes.draw do
  website_url = Rails.application.config.x.website_url

  # Account pages ("/:slug", "/:slug/*"): AccountSlug::Extractor moved the slug into SCRIPT_NAME,
  # so match on that before anything else and send the browser to the website's account page.
  constraints ->(request) { request.script_name.present? } do
    get "my/sessions", to: redirect { |_, request| "#{website_url}#{request.script_name}/sessions" }
    get "/", to: redirect { |_, request| "#{website_url}#{request.script_name}" }
    get "*path", to: redirect { |_, request| "#{website_url}#{request.script_name}" }, format: false
  end

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # API
  namespace :api do
    namespace :v1, defaults: { format: :json } do
      resources :completions, only: %i[ create index destroy ] do
        collection do
          resources :records, only: :create, module: :completions
        end
      end
      resources :flashcards, only: %i[ index show destroy ] do
        collection do
          get :daily
        end
        member do
          post :review
        end
      end
      resources :slash_prompts, only: %i[ index create update destroy ]
      resource :default_prompt, only: %i[ show update ]
      resource :session, only: %i[ show create destroy ] do
        scope module: :sessions do
          resource :heartbeat, only: :show # deprecated: remove in API v2 — use GET /api/v1/session
          resource :magic_link, only: :create
        end
      end
      resource :identity, only: :show
      resource :onboarding, only: :create
      namespace :my do
        resources :sessions, only: %i[ index destroy ]
      end
      resource :stats, only: :show

      resource :device, only: [] do
        scope module: :devices do
          resource :authorization, only: %i[ create show update ], path: "authorization(/:user_code)"
          resource :token, only: :create
        end
      end
      namespace :admin do
        resource :stats, only: :show
      end
      namespace :test do
        get :private, to: "private#show"
        get :public, to: "public#show"
      end
    end
  end

  # Admin: Mission Control Jobs (staff session cookie auth)
  mount MissionControl::Jobs::Engine, at: "/admin/jobs"

  # Devs only
  if Rails.env.development?
    namespace :dev do
      mount LetterOpenerWeb::Engine, at: "/letter_opener"
    end
  end

  # Core serves no pages: the website owns all UI. Old Rails page URLs (bookmarks, emails,
  # older CLIs) permanently redirect there. Only GETs; anything else 404s as before.
  # "/" was the dashboard entry (the macOS app's "Manage on the web" opens it); /login forwards to the account.
  get "/", to: redirect("#{website_url}/login")
  get "session", to: redirect("#{website_url}/login")
  get "session/new", to: redirect("#{website_url}/login")
  get "session/magic_link", to: redirect("#{website_url}/login")
  get "session/menu", to: redirect("#{website_url}/login")
  get "dashboard", to: redirect("#{website_url}/login")
  get "my/sessions", to: redirect("#{website_url}/login")
  get "onboarding/new", to: redirect("#{website_url}/onboarding")
  get "admin", to: redirect("#{website_url}/admin")
  get "admin/stats", to: redirect("#{website_url}/admin")
  get "device/authorization(/:user_code)", to: redirect { |params, request|
    user_code = params[:user_code].presence || request.query_parameters["user_code"].presence
    user_code ? "#{website_url}/device?#{{ code: user_code }.to_query}" : "#{website_url}/device"
  }
end
