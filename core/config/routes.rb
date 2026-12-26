Rails.application.routes.draw do
  resource :session do
    scope module: :sessions do
      # resources :transfers
      resource :magic_link
      resource :menu
    end
  end
  namespace :my do
    resources :sessions, only: [ :index, :destroy ]
  end

  resource :onboarding, only: %i[ new create ]
  resource :device, only: [] do
    scope module: :devices do
      resource :authorization, only: [ :show, :update ], path: "authorization(/:user_code)"
    end
  end


  # Dashboard is now at the "root" of the mounted slug
  # Because the middleware moves the slug to SCRIPT_NAME,
  # Rails sees "/" as the path for the dashboard.
  resource :dashboard, only: :show

  # Defines the root path route ("/")
  root to: "dashboards#show"

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # API
  namespace :api do
    namespace :v1, defaults: { format: :json } do
      resources :completions, only: %i[ create index destroy ] do
        collection do
          resources :records, only: :create, module: :completions
        end
      end
      resources :review_cards, only: %i[ index show create destroy ] do
        collection do
          get :daily
          post :distill
        end
        member do
          post :review
        end
      end
      resources :slash_prompts, only: %i[ index create update destroy ]
      resource :default_prompt, only: %i[ show update ]
      resource :session, only: %i[show destroy] do
        scope module: :sessions do
          resource :heartbeat, only: :show # deprecated: remove in API v2 — use GET /api/v1/session
        end
      end
      resource :stats, only: :show

      resource :device, only: [] do
        scope module: :devices do
          resource :authorization, only: :create
          resource :token, only: :create
        end
      end
      namespace :test do
        get :private, to: "private#show"
        get :public, to: "public#show"
      end
    end
  end

  # Admin
  get "admin" => "admin#show", as: :admin
  namespace :admin do
    resource :stats, only: :show
    mount MissionControl::Jobs::Engine, at: "/jobs"
  end

  # Devs only
  if Rails.env.development?
    namespace :dev do
      mount LetterOpenerWeb::Engine, at: "/letter_opener"
    end
  end
end
