# frozen_string_literal: true

# メールをその場で送る（キューに積まない）。
#
# 送れたかどうかが呼び出し元に分かるので、送信と DB の更新を 1 つのトランザクションにまとめられる。
# 送れなかったときは、原因をログに残して DeliveryError を出す。
class MailDeliverer
  # メールを送れなかった。原因の例外は cause に入る
  class DeliveryError < StandardError; end

  # ログに書く原因の数の上限 (cause をたどる深さ)
  MAX_CAUSES = 5

  def deliver(message)
    message.deliver_now
  rescue StandardError => e
    Rails.logger.error("メールを送れませんでした: #{describe(e)}")
    raise DeliveryError, e.message
  end

  private

  # 例外と、その原因 (cause) を、外側から順につないだ説明。
  #
  # SMTP サーバに断られた理由は、原因の側にしか残らないことがある。たとえば Google の SMTP リレーは、
  # 差出人を断る (550) と、そのあとの QUIT に答えずに接続を切る。net-smtp は、後始末の QUIT で出た例外
  # (OpenSSL::SSL::SSLError: SSL_read: unexpected eof while reading) を出すので、断られた理由
  # (Net::SMTPFatalError: 550 ...) は cause に入る。
  def describe(error)
    chain = []
    while error && chain.size < MAX_CAUSES
      chain << "#{error.class}: #{error.message.to_s.squish}"
      error = error.cause
    end
    chain.join(' / 原因: ')
  end
end
