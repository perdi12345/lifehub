Rails.application.routes.draw do
  # Devise / JWT
  devise_for :users,
    path: "api/v1/auth",
    path_names: { sign_in: "sign_in", sign_out: "sign_out", registration: "" },
    controllers: {
      sessions:      "api/v1/auth/sessions",
      registrations: "api/v1/auth/registrations",
    }

  namespace :api do
    namespace :v1 do
      # User info
      get  "me", to: "users#me"
      patch "me", to: "users#update"
      patch "me/password", to: "users#update_password"
      get "dashboard", to: "dashboard#show"
      delete "records/:feature", to: "records#destroy"

      namespace :admin do
        get "overview", to: "overview#show"
        resources :users, only: %i[index show destroy] do
          member do
            post :suspend
            post :reactivate
            patch :role, action: :update_role
          end
        end
        get "user_operation_logs", to: "user_operation_logs#index"
        get "access_counts", to: "access_counts#index"
        get "visitors", to: "visitors#index"
      end

      # Assets
      resources :assets, only: %i[index create update destroy]
      resources :asset_snapshots, only: %i[index create update destroy] do
        collection do
          post :bulk_create
        end
      end

      # Legacy money
      resources :transactions, only: %i[index create update destroy]

      # Memos
      resources :memos, only: %i[index show create update destroy]

      # Files
      resources :files, only: %i[index create destroy] do
        collection do
          post :direct_upload
          post :complete
        end
        member do
          get :download
        end
      end
    end
  end

  # Health check
  get "up", to: proc { [200, {}, ["OK"]] }
end
