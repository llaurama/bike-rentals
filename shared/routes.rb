Rails.application.routes.draw do
  resources :rentals, only: %i[show create] do
    post :close, on: :member
  end
end
