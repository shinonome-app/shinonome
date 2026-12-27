# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::TopPageContentsController do
  describe 'GET /admin/top_page_content/edit' do
    context 'without sign in' do
      it 'redirects to the login page' do
        get '/admin/top_page_content/edit'
        expect(response).to redirect_to(admin_sign_in_path)
      end
    end

    context 'with sign in' do
      let(:user) { create(:user) }

      before { sign_in(user) }

      it 'returns http success' do
        get '/admin/top_page_content/edit'
        expect(response).to have_http_status(:success)
        expect(response.body).to include('トップページHTML編集')
      end

      describe '本文の欄に出す内容' do
        before { EditableContent.delete_all }

        def save_content(status, value, created_at)
          create(:editable_content, area_name: 'top', key: 'main', status:, value:, created_at:)
        end

        def textarea_value
          Capybara.string(response.body).find('textarea[name="editable_content[value]"]').value
        end

        it '古い下書きが残っていても、あとから公開したものを出す' do
          save_content('draft', '<p>old draft</p>', 2.days.ago)
          save_content('published', '<p>published later</p>', 1.day.ago)

          get '/admin/top_page_content/edit'

          expect(textarea_value.strip).to eq('<p>published later</p>')
        end

        it 'version_id を渡すと、その版を読み込む。保存はしない' do
          old = save_content('published', '<p>old version</p>', 3.days.ago)
          save_content('published', '<p>current</p>', 1.day.ago)

          expect { get '/admin/top_page_content/edit', params: { version_id: old.id } }
            .not_to change(EditableContent, :count)

          expect(textarea_value.strip).to eq('<p>old version</p>')
          expect(response.body).to include('本文の欄に読み込みました')
        end

        it 'トップページの本文でない版は読み込まない' do
          other = create(:editable_content, area_name: 'info', key: 'main', value: '<p>other</p>')

          get '/admin/top_page_content/edit', params: { version_id: other.id }

          expect(response).to have_http_status(:not_found)
        end

        it '履歴の各行から、その版の内容と差分を見られる。公開中の版には印がつく' do
          old = save_content('published', '<p>old version</p>', 3.days.ago)
          current = save_content('published', '<p>current</p>', 1.day.ago)

          get '/admin/top_page_content/edit'

          page = Capybara.string(response.body)
          expect(page).to have_link('内容・差分表示', href: "/admin/top_page_content/versions/#{old.id}")
          expect(page).to have_link('内容・差分表示', href: "/admin/top_page_content/versions/#{current.id}")
          expect(page.all('tbody tr').map { |row| row.has_text?('公開中') }).to eq([true, false])
        end

        def draft_line
          Capybara.string(response.body).find('p', text: /\A\s*下書き:/).text.squish
        end

        it '下書きの日時は、公開版よりあとに保存した下書きがあるときだけ出す' do
          save_content('published', '<p>published</p>', 2.days.ago)
          draft = save_content('draft', '<p>newer draft</p>', 1.day.ago)

          get '/admin/top_page_content/edit'

          expect(draft_line).to eq("下書き: #{draft.created_at.strftime('%Y-%m-%d %H:%M')}")
        end

        it '公開版より古い下書きしかなければ、日時は出さない' do
          save_content('draft', '<p>old draft</p>', 2.days.ago)
          save_content('published', '<p>published later</p>', 1.day.ago)

          get '/admin/top_page_content/edit'

          expect(draft_line).to eq('下書き: 公開版より新しい下書きはなし')
        end

        it '下書きが 1 つもなくても、同じ表示にする' do
          save_content('published', '<p>published</p>', 1.day.ago)

          get '/admin/top_page_content/edit'

          expect(draft_line).to eq('下書き: 公開版より新しい下書きはなし')
        end

        it '公開したあとで下書きを保存していれば、その下書きを出す' do
          save_content('published', '<p>published</p>', 2.days.ago)
          save_content('draft', '<p>newer draft</p>', 1.day.ago)

          get '/admin/top_page_content/edit'

          expect(textarea_value.strip).to eq('<p>newer draft</p>')
        end
      end
    end
  end

  describe 'POST /admin/top_page_content' do
    let(:user) { create(:user) }

    before { sign_in(user) }

    it 'creates a draft' do
      expect do
        post '/admin/top_page_content', params: { editable_content: { value: '<p>draft</p>' } }
      end.to change(EditableContent, :count).by(1)

      draft = EditableContent.last
      expect(draft.status).to eq('draft')
      expect(draft.value).to eq('<p>draft</p>')
    end
  end
end
