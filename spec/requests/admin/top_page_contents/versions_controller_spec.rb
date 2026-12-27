# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::TopPageContents::VersionsController do
  def save_content(status, value, created_at)
    create(:editable_content, area_name: 'top', key: 'main', status:, value:, created_at:,
                              published_at: (created_at if status == 'published'))
  end

  def diff_lines(kind)
    Capybara.string(response.body).all(%(tr[data-diff-line="#{kind}"] td:last-child)).map(&:text)
  end

  describe 'GET /admin/top_page_content/versions/:id' do
    context 'without sign in' do
      it 'redirects to the login page' do
        get "/admin/top_page_content/versions/#{create(:editable_content, area_name: 'top', key: 'main').id}"
        expect(response).to redirect_to(admin_sign_in_path)
      end
    end

    context 'with sign in' do
      let!(:first) { save_content('published', "<p>one</p>\n<p>two</p>\n", 3.days.ago) }
      let!(:second) { save_content('draft', "<p>one</p>\n<p>TWO</p>\n", 2.days.ago) }
      let!(:current) { save_content('published', "<p>one</p>\n<p>two</p>\n<p>three</p>\n", 1.day.ago) }

      before do
        EditableContent.where.not(id: [first, second, current]).delete_all
        sign_in(create(:user))
      end

      it '過去の版は、公開中の内容から何が変わるかを出す' do
        get "/admin/top_page_content/versions/#{second.id}"

        expect(response).to have_http_status(:success)
        expect(diff_lines('removed')).to eq(['<p>two</p>', '<p>three</p>'])
        expect(diff_lines('added')).to eq(['<p>TWO</p>'])
      end

      it 'base=previous では、1 つ前に保存した版から何が変わったかを出す' do
        get "/admin/top_page_content/versions/#{second.id}", params: { base: 'previous' }

        expect(diff_lines('removed')).to eq(['<p>two</p>'])
        expect(diff_lines('added')).to eq(['<p>TWO</p>'])
      end

      it '公開中の版は、1 つ前に保存した版と比べる' do
        get "/admin/top_page_content/versions/#{current.id}"

        expect(response.body).to include('公開中')
        expect(diff_lines('removed')).to eq(['<p>TWO</p>'])
        expect(diff_lines('added')).to eq(['<p>two</p>', '<p>three</p>'])
      end

      it '最初の版に、1 つ前の版はない' do
        get "/admin/top_page_content/versions/#{first.id}", params: { base: 'previous' }

        expect(response.body).to include('これより前に保存した版はありません。')
      end

      it '全文と、編集画面に読み込むリンクを出す' do
        get "/admin/top_page_content/versions/#{second.id}"

        page = Capybara.string(response.body)
        expect(page.find('pre').text).to eq("<p>one</p>\n<p>TWO</p>\n")
        expect(page).to have_link('この版を編集画面の本文に読み込む', href: "/admin/top_page_content/edit?version_id=#{second.id}")
      end

      it 'トップページの本文でない版は見せない' do
        other = create(:editable_content, area_name: 'info', key: 'main')

        get "/admin/top_page_content/versions/#{other.id}"

        expect(response).to have_http_status(:not_found)
      end
    end
  end
end
