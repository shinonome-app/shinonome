# frozen_string_literal: true

module Admin
  module Proofreads
    # 校正受付発注
    class OrdersController < ApplicationController
      before_action :set_proofread
      before_action :reject_ordered

      def new
        @order_form = ::Admin::Proofreads::OrderForm.new
      end

      def create
        @order_form = ::Admin::Proofreads::OrderForm.new(order_params, proofread: @proofread)
        unless @order_form.sendable?
          render :new, status: :unprocessable_content
          return
        end

        @order_form.send!

        redirect_to admin_proofreads_path, success: '送信しました.'
      rescue ::Admin::Proofreads::OrderForm::AlreadyOrderedError
        # 画面を開いた後で、別のリクエストが先に送付していた
        reject_ordered_response
      rescue MailDeliverer::DeliveryError
        # 送付は取り消されている。画面には DB の状態を出し直す
        set_proofread
        @order_form.errors.add(:base, 'メールを送信できなかったため、送付を取り消しました。時間をおいて、もう一度送付してください。')
        render :new, status: :unprocessable_content
      end

      private

      def set_proofread
        @proofread = Proofread.find(params[:id])
        @worker = @proofread.worker
        @worker_secret = @worker.worker_secret
        @work = @proofread.work
      end

      # 発注済みの校正受付には、もう一度送らない
      def reject_ordered
        reject_ordered_response if @proofread.ordered?
      end

      def reject_ordered_response
        redirect_to admin_proofread_path(@proofread), alert: 'すでに送付済みのため、送付できません。'
      end

      def order_params
        params.require(:proofread).permit(:mail_memo, :work_id, :cc_flag)
      end
    end
  end
end
