# frozen_string_literal: true

# ログインを外部の IdP（OpenID Connect）に移したので、使わなくなったパスワードまわりの列を消す。
# - encrypted_password: bcrypt のハッシュ
# - old_password: 旧システムのパスワード（ソルトなしの MD5）
# - reset_password_token / reset_password_sent_at / remember_created_at / failed_attempts / locked_at: Devise 用
# ハッシュを DB に残しておくと、ダンプやバックアップが漏れたときに元のパスワードを割り出される。
#
# 戻す（down）と列は元の形で作り直されるが、消した値は戻らない。
class RemoveUnusedPasswordColumnsFromUsers < ActiveRecord::Migration[8.1]
  def change
    remove_index :users, :reset_password_token, unique: true

    change_table :users, bulk: true do |t|
      t.remove :encrypted_password, type: :string, default: '', null: false
      t.remove :old_password, type: :string
      t.remove :reset_password_token, type: :string
      t.remove :reset_password_sent_at, type: :datetime, precision: nil
      t.remove :remember_created_at, type: :datetime, precision: nil
      t.remove :failed_attempts, type: :integer, default: 0, null: false
      t.remove :locked_at, type: :datetime
    end
  end
end
