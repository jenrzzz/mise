Rails.application.routes.draw do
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
  resources :ingredients, only: %i[index show new create edit update]
  resources :tags, only: %i[index]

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
  resources :chat_sessions, only: [] do
    resources :chat_messages, only: %i[create]
  end

  # hob's sentinel (docs/HOB.md): the manifest of what mise offers agents, and
  # the signed door each capability is delivered through. Names have dots.
  get "hob/capabilities", to: "sentinel#index", as: :hob_capabilities
  post "hob/capabilities/:name", to: "sentinel#call", as: :hob_capability, name: %r{[^/]+}

  # Health check for load balancers
  get "up" => "rails/health#show", as: :rails_health_check

  # Root path
  root "recipes#index"
end
