# frozen_string_literal: true

# 青空文庫（受付）のメールアドレスを設定した状態で example を実行する。
# CC の宛先を確かめる spec で `include_context 'with reception email'` として使う。
RSpec.shared_context 'with reception email' do
  let(:reception_email) { 'reception@example.com' }

  around do |example|
    original = Rails.application.config.x.reception_email
    Rails.application.config.x.reception_email = reception_email
    example.run
  ensure
    Rails.application.config.x.reception_email = original
  end
end
