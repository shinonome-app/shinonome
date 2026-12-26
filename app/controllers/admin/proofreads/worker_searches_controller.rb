# frozen_string_literal: true

module Admin
  module Proofreads
    # 校正受付の編集画面で、耕作員を探し直す（「再検索」）。
    #
    # 入力途中のフォーム全体を受け取り、編集画面を描画し直す。DB は更新しない。
    # フォームには耕作員の氏名やメールアドレスが入っているので、URL に載る GET ではなく PATCH で受ける。
    class WorkerSearchesController < ApplicationController
      include ProofreadFormEditing

      # PATCH /admin/proofreads/1/worker_search
      def update
        proofread = Proofread.find(params[:proofread_id])
        redirect_unless_editable(proofread)
        return if performed?

        @proofread_form = ::Admin::ProofreadForm.new(proofread_form_params, proofread:, current_admin_user:)

        # フォームは、耕作員 ID が指定されているとその耕作員の名前と読みで上書きする。
        # 探し直すのは画面に入力された名前なので、入力された値に戻す。
        form_params = params[:admin_proofread_form]
        @proofread_form.worker_name = form_params[:worker_name]
        @proofread_form.worker_kana = form_params[:worker_kana]
        @proofread_form.email = form_params[:email]
        @proofread_form.url = form_params[:url]

        @worker, @worker_secret = @proofread_form.worker_and_worker_secret

        render 'admin/proofreads/edit'
      end
    end
  end
end
