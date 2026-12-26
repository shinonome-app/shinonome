# frozen_string_literal: true

module Admin
  module Proofreads
    # 校正受付発注
    class OrdersController < ApplicationController
      before_action :set_proofread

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
      end

      private

      def set_proofread
        @proofread = Proofread.find(params[:id])
        @worker = @proofread.worker
        @worker_secret = @worker.worker_secret
        @work = @proofread.work
      end

      def order_params
        params.require(:proofread).permit(:mail_memo, :work_id, :cc_flag)
      end
    end
  end
end
