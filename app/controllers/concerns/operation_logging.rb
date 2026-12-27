# frozen_string_literal: true

# 管理画面での操作を記録する（Shinonome::OperationLog）。
#
# DB を書き換える操作では、同じトランザクションの中で呼ぶ。記録できなければ、操作も取り消される。
module OperationLogging
  extend ActiveSupport::Concern

  private

  # user はログイン中の管理者。ログインを断ったときのように管理者が決まらない場合は、
  # user: nil にして、email に IdP が返したアドレスを渡す。
  def record_operation(action, detail: nil, user: current_admin_user, email: user&.email)
    Shinonome::OperationLog.create!(
      user_id: user&.id,
      user_email: email.to_s.truncate(255).presence,
      action:,
      detail:,
      remote_ip: request.remote_ip
    )
  end
end
