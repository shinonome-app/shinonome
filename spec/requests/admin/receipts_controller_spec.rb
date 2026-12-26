# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::ReceiptsController do
  let(:admin_user) { create(:user) }
  let(:receipt) { create(:receipt, title: 'テストタイトル') }

  before do
    sign_in admin_user
    receipt
  end

  describe 'GET /admin/receipts' do
    it 'リクエストが成功し、全ての受付が表示される' do
      get admin_receipts_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Web受付作品一覧')
      expect(response.body).to include('テストタイトル')
    end
  end

  describe 'GET /admin/receipts/:id' do
    it 'リクエストが成功し、指定された受付が表示される' do
      get admin_receipt_path(receipt.id)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('申請内容詳細')
      expect(response.body).to include('テストタイトル')
    end
  end

  describe 'GET /admin/receipts/:id/edit' do
    context '受付が未発注の場合' do
      it 'リクエストが成功し、編集画面が表示される' do
        get edit_admin_receipt_path(receipt.id)

        expect(response).to have_http_status(:found)
        expect(response).to redirect_to(admin_receipt_path(receipt))
        follow_redirect!
        expect(response.body).to include('申請内容詳細')
      end
    end

    context '受付が未発注で、編集画面を開いた場合' do
      let(:receipt) { create(:receipt, :non_ordered, title: '未発注タイトル', kana_type_id: 2) }

      it '保存済みの値がフォームに入っている' do
        get edit_admin_receipt_path(receipt.id)

        expect(response).to have_http_status(:ok)
        html = response.parsed_body
        expect(html.at_css('#receipt_title')['value']).to eq('未発注タイトル')
        expect(html.at_css('#receipt_original_book_title')['value']).to eq(receipt.original_book_title)
        expect(html.at_css('#receipt_memo').text.strip).to eq(receipt.memo.to_s)
        expect(html.at_css('#receipt_kana_type_id option[selected]')['value']).to eq('2')
        expect(html.at_css('#receipt_no_send_mail')['checked']).to be_nil
      end
    end

    context '受付が発注済みの場合' do
      let(:ordered_receipt) { create(:receipt, title: '発注済みタイトル', register_status: :ordered) }

      it 'リダイレクトされる' do
        get edit_admin_receipt_path(ordered_receipt.id)

        expect(response).to redirect_to(admin_receipt_path)
      end
    end
  end

  describe 'PATCH /admin/receipts/:id' do
    let(:worker) { create(:worker) }
    let(:person) { create(:person) }
    let(:valid_params) do
      {
        receipt: {
          title: '更新されたタイトル',
          title_kana: 'こうしんされたタイトルカナ',
          worker_id: worker.id,
          person_id: person.id,
          original_book_title: 'オリジナルタイトル',
          publisher: '出版社',
          first_pubdate: '2025-01-01',
          input_edition: '初版',
          last_name_kana: 'やまだ',
          last_name: '山田',
          first_name_kana: 'たろう',
          first_name: '太郎',
          kana_type_id: 1,
          started_on: '2025-01-02',
          work_status_id: 4,
          copyright_flag: true
        }
      }
    end

    let(:invalid_params) do
      {
        receipt: {
          title: nil # タイトルが必須だが欠けている
        }
      }
    end

    ## 未発注に上書き
    let(:receipt) { create(:receipt, :non_ordered, title: '未発注タイトル') }

    context '有効なパラメータの場合' do
      it '更新が成功し、リダイレクトされる' do
        patch admin_receipt_path(receipt.id), params: valid_params

        expect(response).to redirect_to(admin_receipt_path(receipt.id))
        follow_redirect!
        expect(response.body).to include('更新しました')
        expect(receipt.reload.title).to eq('更新されたタイトル')
      end

      it '「入力のお願い」メールを、CC なしで入力者に送る' do
        perform_enqueued_jobs do
          patch admin_receipt_path(receipt.id), params: valid_params
        end

        expect(ActionMailer::Base.deliveries.size).to eq(1)
        mail = ActionMailer::Base.deliveries.last
        expect(mail.to).to eq([worker.worker_secret.email])
        expect(mail.cc).to be_nil
      end
    end

    context '「メールを送信しない」にチェックした場合' do
      it '更新は成功するが、メールは送らない' do
        params = { receipt: valid_params[:receipt].merge(no_send_mail: 1) }
        perform_enqueued_jobs do
          patch admin_receipt_path(receipt.id), params:
        end

        expect(response).to redirect_to(admin_receipt_path(receipt.id))
        expect(receipt.reload.title).to eq('更新されたタイトル')
        expect(ActionMailer::Base.deliveries.size).to eq(0)
      end
    end

    context '入力者のメールアドレスが登録されていない場合' do
      before { worker.worker_secret.destroy! }

      it 'エラーになり、受付は登録されず、メールも送らない' do
        perform_enqueued_jobs do
          patch admin_receipt_path(receipt.id), params: valid_params
        end

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('入力者のメールアドレスが登録されていないため')
        expect(receipt.reload).to be_non_ordered
        expect(receipt.title).to eq('未発注タイトル')
        expect(ActionMailer::Base.deliveries.size).to eq(0)
      end

      # 受付の email は耕作員のメールアドレスで上書きされ、空にはできないため
      it '「メールを送信しない」にチェックしても登録できない' do
        params = { receipt: valid_params[:receipt].merge(no_send_mail: 1) }
        patch admin_receipt_path(receipt.id), params: params

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('入力者のメールアドレスが登録されていないため')
        expect(receipt.reload).to be_non_ordered
      end

      it '再表示しても、入力した値は保たれる' do
        params = { receipt: valid_params[:receipt].merge(memo: '入力中のメモ', kana_type_id: 2) }
        patch admin_receipt_path(receipt.id), params: params

        html = response.parsed_body
        expect(html.at_css('#receipt_title')['value']).to eq('更新されたタイトル')
        expect(html.at_css('#receipt_original_book_title')['value']).to eq('オリジナルタイトル')
        expect(html.at_css('#receipt_memo').text.strip).to eq('入力中のメモ')
        expect(html.at_css('#receipt_kana_type_id option[selected]')['value']).to eq('2')
      end

      it '再表示しても、メールの選択は保たれる' do
        params = { receipt: valid_params[:receipt].merge(no_send_mail: 1, cc_flag: 1) }
        patch admin_receipt_path(receipt.id), params: params

        html = response.parsed_body
        expect(html.at_css('#receipt_no_send_mail')['checked']).to be_present
        expect(html.at_css('#receipt_cc_flag')['checked']).to be_present
      end

      it '選択していなければ、再表示でもチェックは付かない' do
        patch admin_receipt_path(receipt.id), params: valid_params

        html = response.parsed_body
        expect(html.at_css('#receipt_no_send_mail')['checked']).to be_nil
        expect(html.at_css('#receipt_cc_flag')['checked']).to be_nil
      end
    end

    context '「青空文庫にCCする」にチェックした場合' do
      include_context 'with reception email'

      it '青空文庫に CC して送る' do
        params = { receipt: valid_params[:receipt].merge(no_send_mail: 0, cc_flag: 1) }
        perform_enqueued_jobs do
          patch admin_receipt_path(receipt.id), params:
        end

        expect(ActionMailer::Base.deliveries.size).to eq(1)
        mail = ActionMailer::Base.deliveries.last
        expect(mail.to).to eq([worker.worker_secret.email])
        expect(mail.cc).to eq([reception_email])
      end
    end

    context '無効なパラメータの場合' do
      it '更新が失敗し、エラーメッセージが表示される' do
        patch admin_receipt_path(receipt.id), params: invalid_params

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include('入力エラーがあります')
        expect(receipt.reload.title).not_to eq(nil)
      end
    end

    context '受付が発注済みの場合' do
      let(:ordered_receipt) { create(:receipt, :ordered) }

      it 'リダイレクトされる' do
        patch admin_receipt_path(ordered_receipt.id), params: valid_params

        expect(response).to redirect_to(edit_admin_receipt_path(ordered_receipt.id))
      end
    end
  end
end
