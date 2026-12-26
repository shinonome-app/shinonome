# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::Proofreads::OrdersController do
  let(:admin_user) { create(:user) }
  let(:worker) { create(:worker) }
  let(:worker_secret) { create(:worker_secret, worker:) }
  let(:work) { create(:work, :teihon, :with_person) }
  let(:proofread) { create(:proofread, worker:, work:) }

  before do
    sign_in admin_user
  end

  describe 'GET #new' do
    it 'リクエストが成功し、新規発注画面が表示される' do
      get orders_new_admin_proofread_path(proofread.id)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('ファイルの送付')
      expect(response.body).to include('校正者からの連絡事項')
      expect(response.body).to include('校正者へのメールにそえるメッセージ')
    end
  end

  describe 'GET #new（校正者のメールアドレスが登録されていない場合）' do
    before { worker.worker_secret.destroy! }

    it '発注画面は表示される' do
      get orders_new_admin_proofread_path(proofread.id)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include('ファイルの送付')
    end
  end

  describe 'GET #new（すでに送付済みの場合）' do
    before { proofread.ordered! }

    it '送付内容の確認画面に戻す' do
      get orders_new_admin_proofread_path(proofread.id)

      expect(response).to redirect_to(admin_proofread_path(proofread))
      follow_redirect!
      expect(response.body).to include('すでに送付済みのため、送付できません。')
    end
  end

  describe 'POST /admin/proofreads/orders' do
    let(:valid_params) do
      {
        proofread: {
          mail_memo: 'テストメールメモ',
          work_id: work.id
        }
      }
    end

    let(:invalid_params) do
      {
        proofread: {
          mail_memo: nil, # メモが必須だが欠けている
          work_id: nil
        }
      }
    end

    context '有効なパラメータの場合' do
      it '発注が成功し、メールが送信され、リダイレクトする' do
        perform_enqueued_jobs do
          post orders_admin_proofread_path(proofread.id), params: valid_params
        end

        expect(response).to redirect_to(admin_proofreads_path)
        follow_redirect!
        expect(response.body).to include('送信しました.')

        expect(ActionMailer::Base.deliveries.size).to eq(1)
        expect(ActionMailer::Base.deliveries.last.cc).to be_nil
      end
    end

    context '同じ送付を 2 回送った場合' do
      it 'メールは 1 通だけ送り、2 回目は確認画面に戻す' do
        perform_enqueued_jobs do
          2.times { post orders_admin_proofread_path(proofread.id), params: valid_params }
        end

        expect(ActionMailer::Base.deliveries.size).to eq(1)
        expect(response).to redirect_to(admin_proofread_path(proofread))
        follow_redirect!
        expect(response.body).to include('すでに送付済みのため、送付できません。')
      end
    end

    context 'メールサーバにつながらない場合' do
      include_context 'when mail delivery fails'

      it 'エラーを表示して送付を取り消し、あとでもう一度送付できる' do
        original_status = work.work_status_id
        post orders_admin_proofread_path(proofread.id), params: valid_params

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('メールを送信できなかったため、送付を取り消しました。')
        expect(response.body).to include('テストメールメモ')
        expect(proofread.reload).to be_non_ordered
        expect(work.reload.work_status_id).to eq(original_status)

        # メールサーバが復旧したあと
        allow(AdminMailer).to receive(:order_proofread).and_call_original
        post orders_admin_proofread_path(proofread.id), params: valid_params

        expect(response).to redirect_to(admin_proofreads_path)
        expect(proofread.reload).to be_ordered
        expect(ActionMailer::Base.deliveries.size).to eq(1)
      end
    end

    context '校正者のメールアドレスが登録されていない場合' do
      before { worker.worker_secret.destroy! }

      it 'エラーになり、発注済みにならず、メールも送らない' do
        perform_enqueued_jobs do
          post orders_admin_proofread_path(proofread.id), params: valid_params
        end

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('校正者のメールアドレスが登録されていないため')
        expect(response.body).to include('テストメールメモ')
        expect(proofread.reload).not_to be_ordered
        expect(ActionMailer::Base.deliveries.size).to eq(0)
      end
    end

    context '「青空文庫にCCする」にチェックした場合' do
      include_context 'with reception email'

      it '青空文庫に CC して送る' do
        params = { proofread: valid_params[:proofread].merge(cc_flag: 'cc_reception') }
        perform_enqueued_jobs do
          post orders_admin_proofread_path(proofread.id), params:
        end

        expect(ActionMailer::Base.deliveries.size).to eq(1)
        mail = ActionMailer::Base.deliveries.last
        expect(mail.to).to eq([worker.worker_secret.email])
        expect(mail.cc).to eq([reception_email])
      end
    end
  end
end
