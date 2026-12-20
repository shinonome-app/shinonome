# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Action Mailbox routes' do
  it 'does not route inbound email ingresses' do
    post '/rails/action_mailbox/relay/inbound_emails'
    expect(response).to have_http_status(:not_found)
  end

  it 'draws no Action Mailbox routes at all' do
    paths = Rails.application.routes.routes.map { |route| route.path.spec.to_s }
    expect(paths.grep(%r{\A/rails/(action_mailbox|conductor)})).to be_empty
  end

  # 入力申請・校正申請のフォームを削除したので、ログインなしで届く書き込み用のルートは残っていない。
  # 受付を作り直してルートを足すときは、ここに明示する。
  it 'leaves no write routes outside the admin' do
    write_routes = Rails.application.routes.routes.filter_map do |route|
      path = route.path.spec.to_s
      next if path == '/admin(.:format)' || path.start_with?('/admin/')
      next unless route.verb.split('|').intersect?(%w[POST PUT PATCH DELETE])

      "#{route.verb} #{path}"
    end

    expect(write_routes).to be_empty
  end
end
