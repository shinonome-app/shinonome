# frozen_string_literal: true

module Admin
  class TopPageContentsController < Admin::ApplicationController
    include TopPageContentEditing

    # version_id があれば、その版を本文の欄に読み込む (過去の版に戻すとき)。
    # 読み込むだけで、保存も公開もしない。
    def edit
      load_version if params[:version_id].present?
      load_content
    end

    def create
      @editable_content = EditableContent.new(area_name:, key:, value: content_params[:value], status: 'draft')

      if @editable_content.save
        redirect_to edit_admin_top_page_content_path, success: '下書きを保存しました。'
      else
        load_content
        render :edit, status: :unprocessable_content
      end
    end

    private

    def load_version
      @loaded_version = versions.find(params[:version_id])
      @editable_content = EditableContent.new(value: @loaded_version.value)
    end
  end
end
