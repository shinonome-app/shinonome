# frozen_string_literal: true

require 'rails_helper'

describe 'log_in' do
  before do
    create(:user, username: 'admin1', email: 'taro@example.com')
  end

  describe 'sign_in' do
    context '登録されているアドレスのアカウントの場合' do
      it 'ログインできる' do
        mock_idp_account(email: 'taro@example.com')

        visit '/admin/'
        click_on 'ログイン'

        expect(page).to have_content('top page')
      end
    end

    context '登録されていないアドレスのアカウントの場合' do
      it 'ログインできない' do
        mock_idp_account(email: 'jiro@example.com')

        visit '/admin/'
        click_on 'ログイン'

        expect(page).to have_content('jiro@example.com は管理者として登録されていません')
        expect(page).to have_button('ログイン')
      end
    end
  end
end
