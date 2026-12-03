# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::SessionsController do
  include ActiveSupport::Testing::TimeHelpers

  let(:password) { 'correct-password' }
  let!(:user) { create(:user, password:) }

  # ログインの回数制限（RateLimitedCreate）は Rails.cache に数えるので、例ごとに消す
  before { Rails.cache.clear }

  def sign_in_with(pass)
    post admin_user_session_path, params: { admin_user: { login: user.username, password: pass } }
  end

  describe 'ログアウト' do
    it 'ログアウト前に控えたセッション Cookie は、ログアウト後に使えない' do
      sign_in_with(password)
      get admin_works_path
      expect(response).to have_http_status(:ok)
      old_cookie = cookies['_shinonome_session']

      delete destroy_admin_user_session_path

      cookies['_shinonome_session'] = old_cookie
      get admin_works_path
      expect(response).to redirect_to(new_admin_user_session_path)
    end

    it 'ログアウトすると、ほかの端末のセッションも無効になる' do
      other_device = open_session
      other_device.post admin_user_session_path, params: { admin_user: { login: user.username, password: } }
      other_device.get admin_works_path
      expect(other_device.response).to have_http_status(:ok)

      sign_in_with(password)
      delete destroy_admin_user_session_path

      other_device.get admin_works_path
      # redirect_to マッチャーはテスト本体のセッションのレスポンスを見るので、location で比べる
      expect(other_device.response.location).to eq(new_admin_user_session_url)
    end

    it 'ログアウト後に、もう一度ログインできる' do
      sign_in_with(password)
      delete destroy_admin_user_session_path

      sign_in_with(password)
      get admin_works_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'タイムアウト' do
    it '最後の操作から 12時間を過ぎるとログアウトされる' do
      sign_in_with(password)
      get admin_works_path

      travel 12.hours + 1.minute do
        get admin_works_path
        # Devise はタイムアウト時、いったん元のページへリダイレクトし、そこからログイン画面へ送る
        expect(response).to redirect_to(admin_works_path)
        follow_redirect!
        expect(response).to redirect_to(new_admin_user_session_path)
      end
    end

    it '12時間以内に操作していればログインしたまま' do
      sign_in_with(password)

      travel 11.hours do
        get admin_works_path
        expect(response).to have_http_status(:ok)
      end
    end

    it 'タイムアウトでは session_token を更新しない（ほかの端末を巻き込まない）' do
      sign_in_with(password)
      get admin_works_path
      token = user.reload.session_token

      travel 12.hours + 1.minute do
        get admin_works_path
      end

      expect(user.reload.session_token).to eq(token)
    end
  end

  describe 'アカウントのロック' do
    def fail_sign_in(times)
      times.times do
        sign_in_with('wrong-password')
        Rails.cache.clear # IP ごとの回数制限ではなく、アカウントのロックを確かめる
      end
    end

    it '10回続けて失敗すると、正しいパスワードでもログインできない' do
      fail_sign_in(10)

      sign_in_with(password)
      get admin_works_path

      expect(user.reload).to be_access_locked
      expect(response).to redirect_to(new_admin_user_session_path)
    end

    it '9回までの失敗ならロックされない' do
      fail_sign_in(9)

      sign_in_with(password)
      get admin_works_path

      expect(response).to have_http_status(:ok)
    end

    it 'ロックは 1時間で解除される' do
      fail_sign_in(10)

      travel 1.hour + 1.minute do
        sign_in_with(password)
        get admin_works_path
        expect(response).to have_http_status(:ok)
      end
    end
  end
end
