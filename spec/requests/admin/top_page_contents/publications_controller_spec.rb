# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::TopPageContents::PublicationsController do
  describe 'POST /admin/top_page_content/publication' do
    let(:user) { create(:user) }

    before { sign_in(user) }

    it 'creates a published entry' do
      expect do
        post '/admin/top_page_content/publication', params: { editable_content: { value: '<p>published</p>' } }
      end.to change(EditableContent, :count).by(1)

      published = EditableContent.last
      expect(published.status).to eq('published')
      expect(published.published_at).not_to be_nil
      expect(published.value).to eq('<p>published</p>')
    end

    it 'creates a published entry with a natsuzora fragment' do
      expect do
        post '/admin/top_page_content/publication',
             params: { editable_content: { value: '<p>total: {[ works_count ]}</p>' } }
      end.to change(EditableContent, :count).by(1)
    end

    it 'rejects an invalid natsuzora fragment' do
      expect do
        post '/admin/top_page_content/publication', params: { editable_content: { value: '{[#if' } }
      end.not_to change(EditableContent, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('natsuzoraテンプレートとして不正です')
    end

    it '誰がどの版を公開したかを記録する' do
      post '/admin/top_page_content/publication', params: { editable_content: { value: '<p>published</p>' } }

      expect(Shinonome::OperationLog.last).to have_attributes(
        action: 'top_page_publish', user_id: user.id, detail: "版 ID: #{EditableContent.last.id}"
      )
    end

    it '公開できなかったときは記録しない' do
      expect do
        post '/admin/top_page_content/publication', params: { editable_content: { value: '{[#if' } }
      end.not_to change(Shinonome::OperationLog.where(action: 'top_page_publish'), :count)
    end
  end

  describe 'DELETE /admin/top_page_content/publication' do
    let(:user) { create(:user) }

    before { sign_in(user) }

    it '公開の解除を記録する' do
      post '/admin/top_page_content/publication', params: { editable_content: { value: '<p>published</p>' } }
      published = EditableContent.last

      expect { delete '/admin/top_page_content/publication' }.to change(EditableContent, :count).by(-1)
      expect(Shinonome::OperationLog.last).to have_attributes(
        action: 'top_page_unpublish', user_id: user.id, detail: "版 ID: #{published.id}"
      )
    end

    it '公開しているものがなければ記録しない' do
      # テスト用の DB には、seed で入れた公開中の本文がある
      EditableContent.where(status: 'published').delete_all

      expect do
        delete '/admin/top_page_content/publication'
      end.not_to change(Shinonome::OperationLog.where(action: 'top_page_unpublish'), :count)

      expect(response).to redirect_to('/admin/top_page_content/edit')
    end
  end
end
