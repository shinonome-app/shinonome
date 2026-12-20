# frozen_string_literal: true

# Rspec support module for sessions (sign in/out)
module SystemSpecHelper
  include OmniauthSpecHelper

  # 管理者としてログインする（IdP でのログインを模擬して、ログイン画面のボタンから入る）
  def sign_in(user)
    mock_idp_account(email: user.email)
    visit '/admin/sign_in'
    click_on 'ログイン'
    # ログインが済んで管理画面のトップに着くまで待つ
    expect(page).to have_current_path('/admin')
  end
end
