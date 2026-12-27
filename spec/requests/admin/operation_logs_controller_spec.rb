# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::OperationLogsController do
  let(:user) { create(:user) }

  describe 'GET /admin/operation_logs' do
    it 'ログインしていなければ、ログイン画面へ送る' do
      get admin_operation_logs_path

      expect(response).to redirect_to(admin_sign_in_path)
    end

    it '記録を新しい順に表示する' do
      sign_in(user)
      Shinonome::OperationLog.create!(action: 'user_destroy', user_id: user.id, user_email: user.email,
                                      detail: 'olduser <old@example.com>（ID: 99）', remote_ip: '192.0.2.1')

      get admin_operation_logs_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('管理者の削除', 'olduser &lt;old@example.com&gt;（ID: 99）', '192.0.2.1')
      # ログインの記録（sign_in によるもの）より上に出る
      expect(response.body.index('管理者の削除')).to be < response.body.index('<td class="">ログイン</td>')
    end

    it '記録の中のタグは、そのまま文字として表示する' do
      sign_in(user)
      Shinonome::OperationLog.create!(action: 'login_rejected', user_email: '<script>alert(1)</script>@example.com')

      get admin_operation_logs_path

      expect(response.body).to include('&lt;script&gt;alert(1)&lt;/script&gt;@example.com')
      expect(response.body).not_to include('<script>alert(1)</script>')
    end
  end
end
