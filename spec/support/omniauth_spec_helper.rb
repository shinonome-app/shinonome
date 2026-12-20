# frozen_string_literal: true

# テストでは IdP へ問い合わせず、OmniAuth のモックを使う。
# POST /admin/auth/oidc は、そのままコールバックへリダイレクトされる。
# （IdP とのやりとりそのものは spec/lib/middleware/admin_oidc_strategy_spec.rb で確かめる）
OmniAuth.config.test_mode = true

RSpec.configure do |config|
  # メールアドレスの制限（ADMIN_EMAIL_PATTERNS）は、確かめる spec だけが設定する
  config.after do
    OmniAuth.config.mock_auth[:oidc] = nil
    Rails.configuration.x.admin_email_patterns = []
  end
end

# IdP でのログインを模擬する
module OmniauthSpecHelper
  # 次のログインで IdP が返すアカウントを決める（OpenID Connect の email と email_verified のクレーム）
  def mock_idp_account(email:, email_verified: true)
    OmniAuth.config.mock_auth[:oidc] = OmniAuth::AuthHash.new(
      provider: 'oidc',
      uid: '123456789012345678901',
      info: { email:, email_verified: }
    )
  end

  # IdP での認証そのものが失敗した場合（利用者が拒否した、など）
  def mock_idp_failure(reason = :access_denied)
    OmniAuth.config.mock_auth[:oidc] = reason
  end
end
