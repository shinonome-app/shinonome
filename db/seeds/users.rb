# frozen_string_literal: true

# 管理者は外部の IdP（OpenID Connect）でログインする。email が、ログインを許可するアカウントのメールアドレスになる。
# - 開発・テストでは admin@example.com を作る（開発環境では「開発用ログイン」でこのアドレスを入力する）
# - それ以外（staging や本番で USE_ALL_SEEDS 等を付けて実行した場合）は、
#   SEED_ADMIN_EMAIL で指定したアドレスの管理者を作る（なければ中止）
admin_email =
  if Rails.env.local?
    ENV.fetch('SEED_ADMIN_EMAIL', 'admin@example.com')
  else
    ENV.fetch('SEED_ADMIN_EMAIL') { abort 'SEED_ADMIN_EMAIL を指定してください' }
  end

Shinonome::User.create!(username: 'admin', email: admin_email)

# ダミーの管理者（example.com のアドレスなので、実在のアカウントではログインできない）
10.times do |i|
  n = i + 1
  Shinonome::User.create!(username: "user#{n}", email: "shinonome-user#{n}@example.com")
end
