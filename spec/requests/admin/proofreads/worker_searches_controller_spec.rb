# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::Proofreads::WorkerSearchesController do
  let(:admin_user) { create(:user) }
  let(:work) { create(:work, :teihon, :with_person, work_status_id: 5) }
  let(:proofread) { create(:proofread, :non_ordered, work:, worker: nil) }
  let(:params) do
    {
      admin_proofread_form: {
        work_id: work.id,
        worker_name: '検索 太郎', worker_kana: 'けんさく たろう',
        email: 'typed@example.com', url: 'https://example.com/typed',
        original_book_title: '入力中の底本名', publisher: '入力中の出版社', first_pubdate: '2025', input_edition: '初版',
        original_book_title2: '', publisher2: '', first_pubdate2: ''
      }
    }
  end

  before { sign_in admin_user }

  describe 'PATCH /admin/proofreads/:proofread_id/worker_search' do
    it '入力途中の内容のまま、似た名前の耕作員を候補に出す' do
      similar = create(:worker, name: '検索 太郎', name_kana: 'けんさく たろう')
      other = create(:worker, name: '別人 花子', name_kana: 'べつじん はなこ')

      patch admin_proofread_worker_search_path(proofread), params: params

      expect(response).to have_http_status(:ok)
      html = response.parsed_body
      expect(html.text).to include('申請内容確認')
      expect(html.at_css('#admin_proofread_form_worker_name')['value']).to eq('検索 太郎')
      expect(html.at_css('#admin_proofread_form_email')['value']).to eq('typed@example.com')
      expect(html.at_css('#admin_proofread_form_original_book_title')['value']).to eq('入力中の底本名')
      expect(html.at_css("#admin_proofread_form_worker_id_#{similar.id}")).to be_present
      expect(html.at_css("#admin_proofread_form_worker_id_#{other.id}")).to be_nil
    end

    it '何も保存しない' do
      expect { patch admin_proofread_worker_search_path(proofread), params: params }
        .not_to(change { [Worker.count, WorkWorker.count, proofread.reload.updated_at] })

      expect(proofread.reload).to be_non_assigned
    end

    it '再検索の結果から、そのまま関連付けを送れる' do
      patch admin_proofread_worker_search_path(proofread), params: params

      form = response.parsed_body.at_css('form')
      expect(form['action']).to eq(admin_proofread_path(proofread))
      expect(form.at_css('input[name="_method"]')['value']).to eq('patch')
    end

    it '発注済みなら、送付内容の確認画面に送る' do
      proofread.update!(worker: create(:worker), assign_status: :assigned, order_status: :ordered)

      patch admin_proofread_worker_search_path(proofread), params: params

      expect(response).to redirect_to(admin_proofread_path(proofread))
    end

    it '関連付け済みなら、送付画面に送る' do
      proofread.update!(worker: create(:worker), assign_status: :assigned)

      patch admin_proofread_worker_search_path(proofread), params: params

      expect(response).to redirect_to(orders_new_admin_proofread_path(proofread))
    end
  end

  describe 'GET /admin/proofreads/:id/edit' do
    it 'URL にフォームの値を付けても使わない（保存済みの内容を出す）' do
      get edit_admin_proofread_path(proofread), params: params

      expect(response).to have_http_status(:ok)
      html = response.parsed_body
      expect(html.at_css('#admin_proofread_form_worker_name')['value']).to eq(proofread.worker_name)
      expect(html.at_css('#admin_proofread_form_email')['value']).to eq(proofread.email)
    end
  end
end
