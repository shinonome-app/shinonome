# frozen_string_literal: true

# ログインしていなくても使える create（管理画面のログイン・パスワードリセット）を IP ごとに回数制限する。
# - ログイン：パスワードの総当たり対策
# - パスワードリセット：メールを送るので、任意のアドレスへの大量送信の踏み台にされないようにする
#
# カウンタは Rails.cache に保存される。
module RateLimitedCreate
  extend ActiveSupport::Concern

  included do
    rate_limit to: 10, within: 10.minutes, only: :create,
               with: -> { render TooManyRequestsComponent.new, layout: 'application', status: :too_many_requests }
  end
end
