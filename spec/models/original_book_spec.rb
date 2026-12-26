# frozen_string_literal: true

# == Schema Information
#
# Table name: original_books
#
#  id            :bigint           not null, primary key
#  first_pubdate :text
#  input_edition :text
#  note          :text
#  proof_edition :text
#  publisher     :text
#  title         :text             not null
#  created_at    :datetime         not null
#  updated_at    :datetime         not null
#  booktype_id   :bigint
#  work_id       :bigint
#
# Indexes
#
#  index_original_books_on_booktype_id  (booktype_id)
#  index_original_books_on_work_id      (work_id)
#
# Foreign Keys
#
#  fk_rails_...  (booktype_id => booktypes.id)
#  fk_rails_...  (work_id => works.id)
#

require 'rails_helper'

RSpec.describe OriginalBook do
  describe '#shown_note' do
    it '前後の空白 (全角の空白を含む) を除く' do
      expect(OriginalBook.new(note: "　1989（平成元）年11月15日34刷改版<br>\n字下げあり\n").shown_note)
        .to eq("1989（平成元）年11月15日34刷改版<br>\n字下げあり")
    end

    it '空白だけの備考と、備考のない底本は、空文字列' do
      expect(OriginalBook.new(note: "　\n ").shown_note).to eq('')
      expect(OriginalBook.new(note: nil).shown_note).to eq('')
    end
  end
end
