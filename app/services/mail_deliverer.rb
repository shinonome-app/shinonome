# frozen_string_literal: true

# メールをその場で送る（キューに積まない）。
#
# 送れたかどうかが呼び出し元に分かるので、送信と DB の更新を 1 つのトランザクションにまとめられる。
# 送れなかったときは、原因をログに残して DeliveryError を出す。
class MailDeliverer
  # メールを送れなかった。原因の例外は cause に入る
  class DeliveryError < StandardError; end

  def deliver(message)
    message.deliver_now
  rescue StandardError => e
    Rails.logger.error("メールを送れませんでした: #{e.class}: #{e.message}")
    raise DeliveryError, e.message
  end
end
