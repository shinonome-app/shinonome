# frozen_string_literal: true

# == Schema Information
#
# Table name: bibclasses
#
#  id         :bigint           not null, primary key
#  name       :text             not null
#  note       :text
#  num        :text             not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  work_id    :bigint           not null
#

# 書誌情報
class Bibclass < ApplicationRecord
  belongs_to :work

  validates :name, presence: true
  validates :num, presence: true

  def to_s
    "#{name} #{num}"
  end
end
