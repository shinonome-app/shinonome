# frozen_string_literal: true

# 耕作員メール送信
class AdminMailSender
  def send(admin_mail_params)
    admin_mail_secret = AdminMailSecret.new(admin_mail_params)
    fill_email(admin_mail_secret) if admin_mail_secret.email.blank?

    # 送信の記録（AdminMailSecret）と送信を 1 つにまとめる。送れなかったときは、記録も残さない
    sent = AdminMailSecret.transaction do
      next false unless admin_mail_secret.save

      MailDeliverer.new.deliver(AdminMailer.send_to_worker(admin_mail_secret))
      true
    end
    Result.new(sent:, admin_mail_secret:)
  rescue MailDeliverer::DeliveryError
    admin_mail_secret.errors.add(:base, 'メールサーバへの送信に失敗しました。時間をおいて、もう一度送信してください。')
    Result.new(sent: false, admin_mail_secret:)
  end

  def fill_email(admin_mail_secret)
    if admin_mail_secret.worker_id.present? # rubocop:disable Style/GuardClause
      worker_secret = Shinonome::WorkerSecret.find_by(worker_id: admin_mail_secret.worker_id)
      admin_mail_secret.email = worker_secret&.email
    end
  end

  # 結果返却用
  class Result
    attr_reader :admin_mail_secret

    def initialize(sent:, admin_mail_secret:)
      @sent = sent
      @admin_mail_secret = admin_mail_secret
    end

    def sent?
      @sent
    end
  end
end
