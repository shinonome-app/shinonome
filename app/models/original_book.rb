# frozen_string_literal: true

# == Schema Information
#
# Table name: original_books
#
#  id            :bigint           not null, primary key
#  first_pubdate :text
#  input_edition :text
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

# 底本
class OriginalBook < ApplicationRecord
  belongs_to :work
  belongs_to :booktype

  has_one :original_book_secret,
          class_name: 'Shinonome::OriginalBookSecret',
          required: true,
          dependent: :destroy

  accepts_nested_attributes_for :original_book_secret, update_only: true

  validates :booktype_id, presence: true # rubocop:disable Rails/RedundantPresenceValidationOnBelongsTo
  validates :title, presence: true
end
