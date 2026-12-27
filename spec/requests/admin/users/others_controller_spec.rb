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

    it '誰が誰を追加したかを記録する' do
      post admin_users_others_url, params: { shinonome_user: valid_attributes }

      added = Shinonome::User.find_by!(username: 'newuser')
      expect(Shinonome::OperationLog.last).to have_attributes(
        action: 'user_create', user_id: user.id, user_email: user.email,
        detail: "newuser <newuser@example.com>（ID: #{added.id}）"
      )
    end

    it '追加できなかったときは記録しない' do
      expect do
        post admin_users_others_url, params: { shinonome_user: invalid_attributes }
      end.not_to change(Shinonome::OperationLog.where(action: 'user_create'), :count)
    end

    it '記録できなければ、追加も取り消す' do
      allow(Shinonome::OperationLog).to receive(:create!).and_raise(ActiveRecord::RecordInvalid)

      expect do
        post admin_users_others_url, params: { shinonome_user: valid_attributes }
      rescue ActiveRecord::RecordInvalid
        nil
      end.not_to change(Shinonome::User, :count)
    end
  end

  describe 'PATCH /update' do
    it 'ログインに使うメールアドレスを変更する' do
      patch admin_users_other_url(user2), params: { shinonome_user: { email: 'changed@example.com' } }

      expect(response).to redirect_to(admin_users_others_url)
      expect(user2.reload.email).to eq('changed@example.com')
    end

    it '変更前と変更後を記録する' do
      patch admin_users_other_url(user2), params: { shinonome_user: { email: 'changed@example.com' } }

      expect(Shinonome::OperationLog.last).to have_attributes(
        action: 'user_update', user_id: user.id,
        detail: "email: other2@example.com → changed@example.com（ID: #{user2.id}）"
      )
    end

    it '何も変わらなければ記録しない' do
      expect do
        patch admin_users_other_url(user2), params: { shinonome_user: { email: user2.email } }
      end.not_to change(Shinonome::OperationLog.where(action: 'user_update'), :count)

      expect(response).to redirect_to(admin_users_others_url)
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

    it '誰が誰を削除したかを記録し、削除した管理者の記録も残す' do
      deleted = Shinonome::User.create! valid_attributes
      delete admin_users_other_url(deleted)

      expect(Shinonome::OperationLog.last).to have_attributes(
        action: 'user_destroy', user_id: user.id,
        detail: "newuser <newuser@example.com>（ID: #{deleted.id}）"
      )
    end
  end
end
