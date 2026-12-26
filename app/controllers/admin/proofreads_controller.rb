# frozen_string_literal: true

module Admin
  # Web入力受付管理
  class ProofreadsController < Admin::ApplicationController
    include ProofreadFormEditing

    # GET /admin/proofreads
    def index
      @proofreads = Proofread.includes(
        :worker,
        :person,
        work: [
          :kana_type,
          :work_status,
          :work_people,
          :people
        ]
      ).active.order(id: :desc)
    end

    # 送付内容確認
    def show
      # @proofread = Proofread.find(params[:id])
      @proofread = Proofread.includes(
        :workfile,
        :worker,
        :person,
        work: [
          :kana_type,
          :work_status,
          :work_people
        ]
      ).find(params[:id])
      @worker = @proofread.worker
      @worker_secret = @worker.worker_secret
      @work = @proofread.work
    end

    # GET /admin/proofreads/1/edit
    #
    # 保存済みの内容で編集画面を開く。入力途中の内容での「再検索」は
    # Admin::Proofreads::WorkerSearchesController が受ける。
    def edit
      proofread = Proofread.find(params[:id])
      redirect_unless_editable(proofread)
      return if performed?

      @proofread_form = Admin::ProofreadForm.new(proofread:, current_admin_user:)
      @worker, @worker_secret = @proofread_form.worker_and_worker_secret
    end

    # PATCH/PUT /admin/proofreads/1
    def update
      proofread = Proofread.find(params[:id])

      @proofread_form = Admin::ProofreadForm.new(proofread_form_params, proofread:, current_admin_user:)
      if @proofread_form.save
        redirect_to admin_proofreads_path, success: '更新しました.'
      else
        flash.now[:alert] = '入力エラーがあります'
        @worker, @worker_secret = @proofread_form.worker_and_worker_secret
        render 'admin/proofreads/edit', status: :unprocessable_content
      end
    end

    # DELETE /admin/proofreads/1
    def destroy
      proofread = Proofread.find(params[:id])
      proofread.deleted_at = Time.zone.now
      proofread.save!
      redirect_to admin_proofreads_url, success: '削除しました.'
    end
  end
end
