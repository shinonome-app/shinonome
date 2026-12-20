# frozen_string_literal: true

require 'rails_helper'

RSpec.describe TopController do
  describe 'GET /index' do
    it 'returns http success' do
      get '/'
      expect(response).to have_http_status(:success)
    end

    it '受付を停止していることを知らせ、申請フォームへのリンクは出さない' do
      get '/'

      expect(response.body).to include('現在、入力受付システムと校正受付システムは停止しています。')
      expect(response.body).not_to include('href="/receipts/new"')
      expect(response.body).not_to include('href="/proofreads"')
    end
  end

  # 入力申請・校正申請のフォームは削除した。ID 一覧（/idlist）だけを残している
  describe '削除した申請フォーム' do
    it '画面は 404 を返す' do
      ['/receipts/new', '/receipts', '/proofreads', '/proofreads/new', '/proofreads/people'].each do |path|
        get path
        expect(response).to have_http_status(:not_found), "GET #{path} が #{response.status} を返した"
      end
    end

    it '送信先は 404 を返す' do
      ['/receipts', '/receipts/previews', '/proofreads', '/proofreads/previews'].each do |path|
        post path
        expect(response).to have_http_status(:not_found), "POST #{path} が #{response.status} を返した"
      end
    end

    it 'ID 一覧は開ける' do
      ['/idlist', '/idlist/people', '/idlist/workers'].each do |path|
        get path, params: { key: 'あ' }
        expect(response).to have_http_status(:ok), "GET #{path} が #{response.status} を返した"
      end
    end
  end
end
