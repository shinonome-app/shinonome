# frozen_string_literal: true

# == Schema Information
#
# Table name: sites
#
#  id         :bigint           not null, primary key
#  name       :text             not null
#  note       :text
#  updated_by :bigint
#  url        :text             not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#

# 関連サイト
class Site < ApplicationRecord
  belongs_to :updated_user,
             class_name: 'Shinonome::User',
             foreign_key: 'updated_by',
             inverse_of: false

  has_many :work_sites, dependent: :destroy
  has_many :works, through: :work_sites

  has_many :person_sites, dependent: :destroy
  has_many :people, through: :person_sites

  has_one :site_secret, class_name: 'Shinonome::SiteSecret', dependent: :destroy

  accepts_nested_attributes_for :site_secret, update_only: true

  validates :name, :url, presence: true
  normalizes :url, with: ->(url) { url.strip }
  validates :url, format: { with: HTTP_URL_FORMAT }, allow_blank: true

  # ページに出す備考 (note)。前後の空白 (全角の空白を含む) を除く。空白だけなら空文字列で、備考の行を出さない
  def shown_note
    note.to_s.gsub(/\A[[:space:]]+|[[:space:]]+\z/, '')
  end
end
