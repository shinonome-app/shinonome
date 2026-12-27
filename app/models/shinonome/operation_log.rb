# frozen_string_literal: true

# == Schema Information
#
# Table name: operation_logs
#
#  id         :bigint           not null, primary key
#  action     :string           not null
#  detail     :text
#  remote_ip  :string
#  user_email :string
#  created_at :datetime         not null
#  user_id    :bigint
#
# Indexes
#
#  index_operation_logs_on_created_at  (created_at)
#  index_operation_logs_on_user_id     (user_id)
#

module Shinonome
  # 管理画面での操作の記録
  #
  # 管理者は全員が同じ権限を持つので、誰がいつ何をしたかを、あとから追えるように残す。
  # 記録するのは、管理者の出入りと、管理者の登録や公開サイトに関わる操作（ACTIONS）。
  # 書き込むのは OperationLogging（コントローラ）。
  #
  # - 追記するだけで、書き換えも削除もしない。
  # - 管理者を削除しても記録は残す。そのため users への外部キーは張らず、その時点のメールアドレスも持つ。
  #   ログインを断ったときは user_id が空で、user_email は IdP が返したアドレス。
  class OperationLog < ApplicationRecord
    self.table_name = :operation_logs

    ACTIONS = {
      'login' => 'ログイン',
      'login_rejected' => 'ログインの拒否',
      'logout' => 'ログアウト',
      'user_create' => '管理者の追加',
      'user_update' => '管理者の変更',
      'user_destroy' => '管理者の削除',
      'top_page_publish' => 'トップページの公開',
      'top_page_unpublish' => 'トップページの公開の解除',
      'site_build_request' => 'サイトの再生成の要求'
    }.freeze

    belongs_to :user, class_name: 'Shinonome::User', optional: true

    validates :action, inclusion: { in: ACTIONS.keys }

    def readonly?
      persisted?
    end

    def action_name
      ACTIONS.fetch(action, action)
    end
  end
end
