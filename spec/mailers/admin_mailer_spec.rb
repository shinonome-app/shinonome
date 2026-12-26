# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AdminMailer do
  include_context 'with reception email'

  describe 'order_receipt' do
    let(:worker_secret) { create(:worker_secret, email: 'to@example.com') }
    let(:worker) { worker_secret.worker }
    let(:receipt) do
      create(:receipt, :work, worker:) do |receipt|
        create(:original_book, work: receipt.work, booktype_id: 1)
      end
    end
    let(:mail) { AdminMailer.order_receipt(receipt) }

    it 'renders the headers' do
      expect(mail.subject).to eq("「#{receipt.title} #{receipt.subtitle}」入力のお願い")
      expect(mail.to).to eq(['to@example.com'])
      expect(mail.from).to eq(['from@example.com'])
    end

    it 'renders the body' do
      expect(mail.body.encoded).to match('青空文庫は、以下の内容で入力申し入れのあった作品を、入力していただけることを確認しました。')
    end

    it 'CC を指定しなければ CC しない' do
      expect(mail.cc).to be_nil
    end

    it 'cc: true なら青空文庫に CC する' do
      mail = AdminMailer.order_receipt(receipt, cc: true)

      expect(mail.to).to eq(['to@example.com'])
      expect(mail.cc).to eq([reception_email])
    end
  end

  describe 'order_proofread' do
    let(:worker) { create(:worker) }
    let(:work) { create(:work, :teihon, :with_person) }
    let(:proofread) { create(:proofread, worker:, work:) }

    it 'CC を指定しなければ CC しない' do
      mail = AdminMailer.order_proofread(proofread, 'メモ')

      expect(mail.to).to eq([worker.worker_secret.email])
      expect(mail.cc).to be_nil
    end

    it 'cc: true なら青空文庫に CC する' do
      mail = AdminMailer.order_proofread(proofread, 'メモ', cc: true)

      expect(mail.to).to eq([worker.worker_secret.email])
      expect(mail.cc).to eq([reception_email])
    end
  end

  describe 'send_to_worker' do
    let(:admin_mail_secret) do
      AdminMailSecret.new(worker_id: 1, email: 'to@example.com', subject: '件名', body: '本文', cc_flag:)
    end
    let(:mail) { AdminMailer.send_to_worker(admin_mail_secret) }

    context 'CC しない場合' do
      let(:cc_flag) { :not_cc }

      it 'CC しない' do
        expect(mail.to).to eq(['to@example.com'])
        expect(mail.cc).to be_nil
      end
    end

    context 'CC する場合' do
      let(:cc_flag) { :cc_reception }

      it '青空文庫に CC する' do
        expect(mail.to).to eq(['to@example.com'])
        expect(mail.cc).to eq([reception_email])
      end
    end
  end
end
