# frozen_string_literal: true

# 校正受付の編集画面（Admin::ProofreadForm）を扱うコントローラに共通の処理
module ProofreadFormEditing
  extend ActiveSupport::Concern

  private

  # 編集画面を出せない状態なら、行き先にリダイレクトする（呼び出し元は performed? で打ち切る）。
  # 発注済みなら送付内容の確認へ、関連付け済みなら送付画面へ送る。
  def redirect_unless_editable(proofread)
    if proofread.ordered?
      redirect_to admin_proofread_path(proofread)
    elsif proofread.assigned?
      redirect_to orders_new_admin_proofread_path(proofread)
    end
  end

  # Only allow a list of trusted parameters through.
  def proofread_form_params
    params.require(:admin_proofread_form).permit(:title, :title_kana, :subtitle, :subtitle_kana, :collection, :collection_kana,
                                                 :original_title, :kana_type_id, :author_display_name,
                                                 :work_id, :worker_id,
                                                 :original_book_title, :publisher, :first_pubdate,
                                                 :input_edition, :proof_edition,
                                                 :original_book_title2, :publisher2, :first_pubdate2,
                                                 :worker_name, :worker_kana,
                                                 :email, :url)
  end
end
