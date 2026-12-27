# frozen_string_literal: true

# 管理画面での操作の記録（Shinonome::OperationLog）。
# 誰がいつ何をしたかを、あとから追えるように残す。
# 管理者を削除しても記録は残すので、users への外部キーは張らず、その時点のメールアドレスも持つ。
class CreateOperationLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :operation_logs do |t|
      t.bigint :user_id
      t.string :user_email
      t.string :action, null: false
      t.text :detail
      t.string :remote_ip
      t.datetime :created_at, null: false

      t.index :user_id
      t.index :created_at
    end
  end
end
