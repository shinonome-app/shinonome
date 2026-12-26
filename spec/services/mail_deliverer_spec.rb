# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MailDeliverer do
  let(:admin_mail_secret) do
    AdminMailSecret.new(worker_id: 1, email: 'to@example.com', subject: '件名', body: '本文', cc_flag: :not_cc)
  end

  describe '#deliver' do
    it 'キューに積まず、その場で送る' do
      MailDeliverer.new.deliver(AdminMailer.send_to_worker(admin_mail_secret))

      expect(ActionMailer::Base.deliveries.size).to eq(1)
      expect(enqueued_jobs).to be_empty
    end

    context 'メールサーバにつながらない場合' do
      include_context 'when mail delivery fails'

      it '原因をログに残して DeliveryError を出す' do
        allow(Rails.logger).to receive(:error)

        expect { MailDeliverer.new.deliver(AdminMailer.send_to_worker(admin_mail_secret)) }
          .to raise_error(MailDeliverer::DeliveryError) { |error| expect(error.cause).to be_a(Errno::ECONNREFUSED) }
        expect(Rails.logger).to have_received(:error).with(/メールを送れませんでした: Errno::ECONNREFUSED/)
      end
    end

    context 'サーバに断られたあと、接続を閉じるところで別の例外が出た場合' do
      # Google の SMTP リレーが差出人を断ったときの形: 断られた理由は、外に出る例外の cause に入る
      let(:message) { AdminMailer.send_to_worker(admin_mail_secret) }

      before do
        allow(message).to receive(:deliver_now) do
          raise Net::SMTPFatalError, "550-5.7.1 Invalid credentials for relay [192.0.2.1].\n550 5.7.1 more"
        rescue Net::SMTPFatalError
          raise OpenSSL::SSL::SSLError, 'SSL_read: unexpected eof while reading'
        end
      end

      it '断られた理由も、原因としてログに残す' do
        allow(Rails.logger).to receive(:error)

        expect { MailDeliverer.new.deliver(message) }.to raise_error(MailDeliverer::DeliveryError)
        expect(Rails.logger).to have_received(:error).with(
          'メールを送れませんでした: OpenSSL::SSL::SSLError: SSL_read: unexpected eof while reading / ' \
          '原因: Net::SMTPFatalError: 550-5.7.1 Invalid credentials for relay [192.0.2.1]. 550 5.7.1 more'
        )
      end
    end
  end
end
