Rails.application.routes.draw do
  # Signing in (docs/AUTH.md): OmniAuth owns /auth/:provider, the household's
  # OIDC provider sends people back to the callback.
  get "login", to: "sessions#new"
  match "auth/:provider/callback", to: "sessions#create", via: %i[get post]
  get "auth/failure", to: "sessions#failure"
  post "logout", to: "sessions#destroy"

  # The iOS app's sign-in sheet, and the API it then speaks with its key.
  get "app/sign_in", to: "app_sign_ins#new"
  post "app/sign_in", to: "app_sign_ins#create"

  namespace :api do
    namespace :v1 do
      resources :app_sessions, only: :create
      resource :session, only: %i[show destroy]

      resources :recipes, only: %i[index show destroy] do
        post :capture, on: :collection
        member do
          post :refine
          post :plan
        end
      end
      resources :recipe_captures, only: %i[index show]
      resource :cook, only: :show # ?recipes=3,1,2: several recipes at once

      get "plan(/:week)", to: "plans#show"
      resources :meal_plans, only: [] do
        resources :planned_meals, only: %i[create destroy]
        resource :shopping_list, only: :create, controller: "shopping_lists"
      end

      resources :shopping_lists, only: %i[index show update] do
        resources :items, only: %i[create update destroy], controller: "shopping_items"
      end

      resource :chat, only: :show do
        resources :messages, only: :create, controller: "chats"
      end
      resources :chats, only: :destroy do
        member do
          post :archive
          post :restore
        end
      end
      resources :chat_archives, only: %i[index show]
    end
  end

  # Core resources
  resources :recipes do
    collection do
      post :capture # AI-first intake: freeform text/URL -> structured recipe
    end
    member do
      post :refine # natural-language edits to an existing recipe
    end
  end
  resources :recipe_captures, only: %i[show] # AI capture progress/result pages
  resources :ingredients, only: %i[index new create]

  # Several recipes at once: /cook?recipes=3,1,2
  get "cook", to: "cooks#show", as: :cook

  # Meal planning: /plan shows the current week, /plan/2026-07-13 a specific one
  get "plan(/:week)", to: "meal_plans#show", as: :plan, week: /\d{4}-\d{2}-\d{2}/
  post "plan/recipes/:recipe_id", to: "meal_plans#add_recipe", as: :plan_recipe
  resources :meal_plans, only: [] do
    resources :planned_meals, only: %i[create destroy]
    resource :shopping_list, only: %i[create], controller: "meal_plan_shopping_lists"
  end

  # Shopping
  resources :shopping_lists, only: %i[index show update] do
    resources :shopping_items, only: %i[create update destroy]
  end

  # Companion chat: /chat is freeform, ?context_type=recipe&context_id=42 is contextual
  get "chat", to: "chat_sessions#show", as: :chat
  resources :chat_archives, path: "chat/archive", only: %i[index show]
  resources :chat_sessions, only: :destroy do
    member do
      post :archive
      post :restore
    end
    resources :chat_messages, only: %i[create]
  end

  # hob's sentinel (docs/HOB.md): the manifest of what mise offers agents, and
  # the signed door each capability is delivered through. Names have dots.
  get "hob/capabilities", to: "sentinel#index", as: :hob_capabilities
  post "hob/capabilities/:name", to: "sentinel#call", as: :hob_capability, name: %r{[^/]+}

  # Installed to a home screen
  get "manifest" => "rails/pwa#manifest", as: :pwa_manifest

  # Health check for load balancers
  get "up" => "rails/health#show", as: :rails_health_check

  # Root path
  root "recipes#index"
end
