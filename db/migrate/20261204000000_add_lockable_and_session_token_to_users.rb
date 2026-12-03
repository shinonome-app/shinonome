# frozen_string_literal: true

# - failed_attempts / locked_at: Devise の :lockable（時間経過で解除するので unlock_token は持たない）
# - session_token: ログアウト時に更新し、それ以前のセッション Cookie を無効にする（Shinonome::User#authenticatable_salt）
class AddLockableAndSessionTokenToUsers < ActiveRecord::Migration[8.0]
  def change
    change_table :users, bulk: true do |t|
      t.integer :failed_attempts, default: 0, null: false
      t.datetime :locked_at
      t.string :session_token
    end
  end
end
