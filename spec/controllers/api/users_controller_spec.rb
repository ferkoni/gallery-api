require 'rails_helper'

RSpec.describe Api::UsersController, type: :controller do
  let(:valid_params) do
    { user: { email: 'newuser@example.com', password: 'password123', password_confirmation: 'password123' } }
  end

  context 'with valid params' do
    it 'creates a user' do
      expect {
        post :create, params: valid_params, as: :json
      }.to change(User, :count).by(1)
    end

    it 'returns http success' do
      post :create, params: valid_params, as: :json
      expect(response).to have_http_status(:ok)
    end

    it 'returns the user email' do
      post :create, params: valid_params, as: :json
      json = JSON.parse(response.body)
      expect(json.dig('data', 'attributes', 'email')).to eq('newuser@example.com')
    end

    it 'does not expose password data' do
      post :create, params: valid_params, as: :json
      expect(response.body).not_to include('password')
    end
  end

  context 'with a duplicate email' do
    before { create(:user, email: 'newuser@example.com') }

    it 'does not create a user' do
      expect {
        post :create, params: valid_params, as: :json
      }.not_to change(User, :count)
    end

    it 'returns 422 unprocessable entity' do
      post :create, params: valid_params, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns an email error message' do
      post :create, params: valid_params, as: :json
      json = JSON.parse(response.body)
      expect(json.dig('errors', 'email')).to include('has already been taken')
    end
  end

  context 'with a missing password' do
    let(:invalid_params) do
      { user: { email: 'newuser@example.com', password: '', password_confirmation: '' } }
    end

    it 'does not create a user' do
      expect {
        post :create, params: invalid_params, as: :json
      }.not_to change(User, :count)
    end

    it 'returns 422 unprocessable entity' do
      post :create, params: invalid_params, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns a password error message' do
      post :create, params: invalid_params, as: :json
      json = JSON.parse(response.body)
      expect(json.dig('errors', 'password')).to include("can't be blank")
    end
  end

  context 'with mismatched password confirmation' do
    let(:invalid_params) do
      { user: { email: 'newuser@example.com', password: 'password123', password_confirmation: 'different' } }
    end

    it 'does not create a user' do
      expect {
        post :create, params: invalid_params, as: :json
      }.not_to change(User, :count)
    end

    it 'returns 422 unprocessable entity' do
      post :create, params: invalid_params, as: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns a password confirmation error message' do
      post :create, params: invalid_params, as: :json
      json = JSON.parse(response.body)
      expect(json.dig('errors', 'password_confirmation')).to include("doesn't match Password")
    end
  end
end
