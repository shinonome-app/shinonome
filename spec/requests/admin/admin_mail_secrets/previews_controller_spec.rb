# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::AdminMailSecrets::PreviewsController do
  let(:admin_user) { create(:user) }
  let(:worker) { create(:worker, name: '青空 太郎') }
  let(:worker_id) { worker.id }
  let(:params) do
    { admin_mail_secret: { worker_id:, subject: '件名', body: '本文', cc_flag: 'not_cc' } }
  end

  before { sign_in admin_user }

  describe 'POST /admin/admin_mail_secrets/previews' do
    it '耕作員のID・名前・メールアドレスを表示する' do
      post(admin_admin_mail_secrets_previews_path, params:)

      expect(response).to have_http_status(:ok)
      text = response.parsed_body.text
      expect(text).to include("ID: #{worker.id}")
      expect(text).to include('名前: 青空 太郎')
      expect(text).to include("email: #{worker.worker_secret.email}")
    end

    context '存在しない耕作員IDの場合' do
      let(:worker_id) { worker.id + 1 }

      it '入力画面に戻してエラーを表示する' do
        post(admin_admin_mail_secrets_previews_path, params:)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('の値が存在しない値になっています')
      end
    end
  end
end
