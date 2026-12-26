# frozen_string_literal: true

module Admin
  module Proofreads
    # 校正受付システム管理画面発注用Form Object
    class OrderForm
      include ActiveModel::Model
      include ActiveModel::Attributes
      include ActiveModel::Validations::Callbacks

      # すでに発注済みの校正受付に、もう一度送ろうとした
      class AlreadyOrderedError < StandardError; end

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

      # 発注済みにして、発注メールを送る。
      # すでに発注済みなら、何もせず AlreadyOrderedError を出す（二重送信を防ぐ）。
      # メールを送れなかったら、発注前の状態に戻して MailDeliverer::DeliveryError を出す。
      def send!
        Proofread.transaction do
          # 同時に届いたリクエストが両方とも送らないよう、行をロックして最新の状態を見る
          raise AlreadyOrderedError if Proofread.lock.find(proofread.id).ordered?

          proofread.ordered!
          work = proofread.work
          work.work_status_id = 9
          work.save!

          # トランザクションの中で送る。送れなければ、ここまでの更新は取り消される
          ProofreadOrderSender.new.send(proofread:, mail_memo:, cc: cc_reception?)
        end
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
