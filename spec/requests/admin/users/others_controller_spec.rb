# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::Users::OthersController do
  let(:valid_attributes) do
    {
      username: 'newuser',
      email: 'newuser@example.com'
    }
  end

  let(:invalid_attributes) do
    {
      username: nil,
      email: 'newuser@example.com'
    }
  end

  let(:user) { create(:user) }
  let(:user2) { create(:user, email: 'other2@example.com', username: 'other2') }

  before { sign_in(user) }

  describe 'GET /' do
    it 'returns http success' do
      get '/admin/users/others'
      expect(response).to have_http_status(:success)
    end
  end

  describe 'POST /create' do
    it 'ユーザー名とメールアドレスだけで管理者を追加する' do
      expect do
        post admin_users_others_url, params: { shinonome_user: valid_attributes }
      end.to change(Shinonome::User, :count).by(1)

      expect(response).to redirect_to(admin_users_others_url)
    end

    it '入力に不備があれば追加しない' do
      expect do
        post admin_users_others_url, params: { shinonome_user: invalid_attributes }
      end.not_to change(Shinonome::User, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  describe 'PATCH /update' do
    it 'ログインに使うメールアドレスを変更する' do
      patch admin_users_other_url(user2), params: { shinonome_user: { email: 'changed@example.com' } }

      expect(response).to redirect_to(admin_users_others_url)
      expect(user2.reload.email).to eq('changed@example.com')
    end
  end

  describe 'DELETE /destroy' do
    before { sign_in user }

    it 'destroys the requested user' do
      user = Shinonome::User.create! valid_attributes
      expect do
        delete admin_users_other_url(user)
      end.to change(Shinonome::User, :count).by(-1)
    end

    it 'redirects to the user list' do
      user = Shinonome::User.create! valid_attributes
      delete admin_users_other_url(user)
      expect(response).to redirect_to(admin_users_others_url)
    end
  end
end
