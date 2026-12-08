Rails.application.routes.draw do
  resources :reservations, only: :create do
    post :collect, on: :member
    post :cancel, on: :member
  end
  resources :rentals, only: %i[show create] do
    post :close, on: :member
  end
end
