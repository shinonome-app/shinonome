# frozen_string_literal: true

module Admin
  class TopPageContentsController < Admin::ApplicationController
    def edit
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

    def area_name
      'top'
    end

    def key
      'main'
    end

    def content_params
      params.fetch(:editable_content, {}).permit(:value)
    end

    def load_content
      @draft = EditableContent.latest_draft_for(area_name, key)
      @published = EditableContent.latest_published_for(area_name, key)
      # 本文の欄には、最後に保存したものを出す (下書きと公開のうち、あとから保存したほう)。
      # 下書きを優先すると、公開したあとも古い下書きが出て、更新できていないように見える。
      # そのまま「更新する」を押すと、その古い下書きが公開されてしまう。
      @editable_content ||= EditableContent.new(value: EditableContent.latest_for(area_name, key)&.value)
      @history = EditableContent.where(area_name:, key:).order(created_at: :desc).limit(50)
    end
  end
end
