Rails.application.routes.draw do
  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    namespace :v1 do
      post "login", to: "sessions#create"
      delete "logout", to: "sessions#destroy"

      get "wallet", to: "wallets#me"
      resources :wallets, only: [ :show ]

      post "transactions/credit", to: "transactions#credit"
      post "transactions/debit", to: "transactions#debit"
      post "transactions/transfer", to: "transactions#transfer"

      get "stocks/price", to: "stocks#price"
      get "stocks/prices", to: "stocks#prices"
      get "stocks/price_all", to: "stocks#price_all"
    end
  end
end
