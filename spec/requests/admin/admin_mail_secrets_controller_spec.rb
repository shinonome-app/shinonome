# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::AdminMailSecretsController do
  let(:admin_user) { create(:user) }
  let(:worker) { create(:worker) }
  let(:params) do
    { admin_mail_secret: { worker_id: worker.id, subject: '件名', body: '本文', cc_flag: 'not_cc' } }
  end

  before { sign_in admin_user }

  describe 'POST /admin/admin_mail_secrets' do
    it 'その場でメールを送り、送信の記録を残す' do
      expect { post admin_admin_mail_secrets_path, params: }.to change(AdminMailSecret, :count).by(1)

      expect(response).to redirect_to(admin_url)
      expect(ActionMailer::Base.deliveries.size).to eq(1)
      expect(ActionMailer::Base.deliveries.last.to).to eq([worker.worker_secret.email])
      expect(enqueued_jobs).to be_empty
    end

    context 'メールサーバにつながらない場合' do
      include_context 'when mail delivery fails'

      it 'エラーを表示し、送信の記録は残さず、入力した内容は保つ' do
        expect { post admin_admin_mail_secrets_path, params: }.not_to change(AdminMailSecret, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('メールサーバへの送信に失敗しました。')
        html = response.parsed_body
        expect(html.at_css('#admin_mail_secret_subject')['value']).to eq('件名')
        expect(html.at_css('#admin_mail_secret_body').text.strip).to eq('本文')
      end
    end
  end
end
