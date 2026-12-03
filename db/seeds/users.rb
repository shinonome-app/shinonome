# frozen_string_literal: true

# 開発・テスト以外（staging や本番で USE_ALL_SEEDS 等を付けて実行した場合）に、
# 既知のパスワードの管理者が作られないようにする。
# - admin のパスワードは SEED_ADMIN_PASSWORD で指定する（なければ中止）
# - ダミーの user1〜user10 は乱数のパスワードにする（ログインには使わない）
admin_password =
  if Rails.env.local?
    'shinonome'
  else
    ENV.fetch('SEED_ADMIN_PASSWORD') { abort 'SEED_ADMIN_PASSWORD を指定してください' }
  end

Shinonome::User.create!(username: 'admin', email: 'admin@example.com', password: admin_password)

10.times do |i|
  n = i + 1
  password = Rails.env.local? ? "shinonome-pass#{n}" : SecureRandom.alphanumeric(24)
  Shinonome::User.create!(username: "user#{n}", email: "shinonome-user#{n}@example.com", password:)
end
