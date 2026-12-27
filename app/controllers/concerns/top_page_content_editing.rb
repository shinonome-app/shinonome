# frozen_string_literal: true

# トップページの本文 (EditableContent の top/main) を扱う管理画面のコントローラ用。
module TopPageContentEditing
  extend ActiveSupport::Concern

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

  # 保存した版 (下書きも公開も)
  def versions
    EditableContent.where(area_name:, key:)
  end

  def published_content
    EditableContent.latest_published_for(area_name, key)
  end

  # 編集画面に出すもの
  def load_content
    @draft = EditableContent.latest_draft_for(area_name, key)
    @published = published_content
    # 本文の欄には、最後に保存したものを出す (下書きと公開のうち、あとから保存したほう)。
    # 下書きを優先すると、公開したあとも古い下書きが出て、更新できていないように見える。
    # そのまま「更新する」を押すと、その古い下書きが公開されてしまう。
    @editable_content ||= EditableContent.new(value: EditableContent.latest_for(area_name, key)&.value)
    @history = versions.order(created_at: :desc).limit(50)
  end
end
