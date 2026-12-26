# frozen_string_literal: true

module Admin
  module Proofreads
    # 校正受付システム管理画面発注用Form Object
    class OrderForm
      include ActiveModel::Model
      include ActiveModel::Attributes
      include ActiveModel::Validations::Callbacks

      attr_reader :proofread

      attribute :work_id, :integer
      attribute :mail_memo, :string
      attribute :cc_flag, :string

      validates :work_id, presence: true
      validates :mail_memo, presence: true

      def initialize(params = nil, proofread: Proofread.new)
        @proofread = proofread
        new_params = params || default_params
        super(new_params)
      end

      def send!
        Proofread.transaction do
          proofread.ordered!
          work = proofread.work
          work.work_status_id = 9
          work.save!
        end
        ProofreadOrderSender.new.send(proofread:, mail_memo:, cc: cc_reception?)
      end

      # 発注メールを送れるか。送れないときは errors に理由を入れる
      def sendable?
        return true if proofread.worker&.worker_secret&.email.present?

        errors.add(:base, '校正者のメールアドレスが登録されていないため、メールを送れません。' \
                          '耕作員にメールアドレスを登録してから送付してください。')
        false
      end

      # 発注メールを青空文庫に CC するか
      def cc_reception?
        cc_flag == 'cc_reception'
      end

      private

      def default_params
        {
          mail_memo: ''
        }
      end
    end
  end
end
