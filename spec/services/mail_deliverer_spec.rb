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
  end
end
