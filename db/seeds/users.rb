# frozen_string_literal: true

# 開発・テスト以外（staging や本番で USE_ALL_SEEDS 等を付けて実行した場合）は、
# 既知のパスワードの管理者が作られないよう、パスワードを乱数にして実行時に表示する
seed_password = lambda do |fixed|
  next fixed if Rails.env.local?

  SecureRandom.alphanumeric(24)
end

users = [['admin', 'admin@example.com', 'shinonome']] +
        (1..10).map { |n| ["user#{n}", "shinonome-user#{n}@example.com", "shinonome-pass#{n}"] }

users.each do |username, email, fixed_password|
  password = seed_password.call(fixed_password)
  Shinonome::User.create!(username:, email:, password:)
  puts "created user: #{username} / #{password}" unless Rails.env.local? # rubocop:disable Rails/Output
end
