# frozen_string_literal: true

# 底本と関連サイトに、公開する備考 (note) を足す。
# これまでの備考は非公開 (original_book_secrets.memo, site_secrets.memo) しかなく、
# 図書カードと作家ページに備考を出せなかった。works の note / work_secrets の memo と同じ分け方にする。
# 既存の memo を note に移すのは rake notes:publish (lib/tasks/notes_publish.rake)。
class AddNoteToOriginalBooksAndSites < ActiveRecord::Migration[8.0]
  def change
    add_column :original_books, :note, :text
    add_column :sites, :note, :text
  end
end
