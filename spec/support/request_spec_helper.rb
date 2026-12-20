# frozen_string_literal: true

# Rspec support module for sessions (sign in/out)
module RequestSpecHelper
  include OmniauthSpecHelper

  # 管理者としてログインする（IdP でのログインを模擬して、実際のログイン処理を通す）
  def sign_in(user)
    mock_idp_account(email: user.email)
    post '/admin/auth/oidc'
    follow_redirect!
  end

  def sign_out(_user = nil)
    delete admin_sign_out_path
  end
end
