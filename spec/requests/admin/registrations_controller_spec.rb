# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::RegistrationsController do
  let(:user) { create(:user) }

  describe 'パスワード変更' do
    before { sign_in(user) }

    it 'GET /admin/edit で変更画面を表示する' do
      get edit_admin_user_registration_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('ユーザー情報更新')
    end

    it 'PUT /admin でパスワードを変更し、管理画面のトップへ戻る' do
      put admin_user_registration_path, params: {
        admin_user: { password: 'new-pass456#', password_confirmation: 'new-pass456#', current_password: 'pass123#' }
      }

      expect(response).to redirect_to(admin_path)
      expect(user.reload.valid_password?('new-pass456#')).to be(true)
    end
  end

  describe '使わない登録系のルート' do
    it 'GET /admin/sign_up は 404 を返す' do
      get '/admin/sign_up'

      expect(response).to have_http_status(:not_found)
    end

    it 'POST /admin は 404 を返す' do
      post '/admin', params: { admin_user: { email: 'new@example.com', password: 'x' } }

      expect(response).to have_http_status(:not_found)
    end

    it 'DELETE /admin は 404 を返す' do
      sign_in(user)
      delete '/admin'

      expect(response).to have_http_status(:not_found)
      expect(Shinonome::User.exists?(user.id)).to be(true)
    end
  end
end
