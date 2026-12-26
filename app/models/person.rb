# frozen_string_literal: true

# == Schema Information
#
# Table name: people
#
#  id              :bigint           not null, primary key
#  basename        :text
#  born_on         :text
#  copyright_flag  :boolean          default(FALSE), not null
#  description     :text
#  died_on         :text
#  first_name      :text
#  first_name_en   :text
#  first_name_kana :text
#  input_count     :integer
#  last_name       :text             not null
#  last_name_en    :text
#  last_name_kana  :text             not null
#  publish_count   :integer
#  sortkey         :text
#  sortkey2        :text
#  updated_by      :bigint
#  url             :text
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#

# 人物(著者等)
class Person < ApplicationRecord
  PERSON_ID_TABLE = [
    %w[あ い う え お],
    %w[か き く け こ],
    %w[さ し す せ そ],
    %w[た ち つ て と],
    %w[な に ぬ ね の],
    %w[は ひ ふ へ ほ],
    %w[ま み む め も],
    ['や', nil, 'ゆ', nil, 'よ'],
    %w[ら り る れ ろ],
    ['わ', nil, 'を', nil, 'ん']
  ].freeze

  belongs_to :updated_user,
             class_name: 'Shinonome::User',
             optional: true,
             foreign_key: 'updated_by',
             inverse_of: false

  has_many :work_people, dependent: :destroy
  has_many :works, through: :work_people
  has_one :base_person, dependent: :destroy
  has_one :original_person, through: :base_person
  has_many :person_sites, dependent: :destroy
  has_many :sites, through: :person_sites

  has_one :person_secret,
          class_name: 'Shinonome::PersonSecret',
          required: true,
          dependent: :destroy

  accepts_nested_attributes_for :person_secret, update_only: true

  before_validation :set_sortkey

  validates :last_name, :last_name_kana, presence: true
  validates :copyright_flag, inclusion: { in: [true, false] }
  validates :input_count, :publish_count, numericality: { only_integer: true }, allow_nil: true
  normalizes :url, with: ->(url) { url.strip }
  validates :url, format: { with: HTTP_URL_FORMAT }, allow_blank: true

  scope :with_name_firstchar, lambda { |char|
    where('(people.sortkey ~ ?) = ?', *Kana.sortkey_filter(char))
  }

  # 一覧での並び順。現行サイト (www.aozora.gr.jp) と同じ、読みの順:
  # sortkey、姓読み、sortkey2、名読み、姓、名。最後は id で決める。
  # komadome-rs の export の SQL (person_indexes.sql など) と同じ規則。変えるときは両方を変える。
  # 文字列は、DB のロケールによらず、文字コードの順に並べる (COLLATE "C"。Work.in_reading_order と同じ理由)。
  scope :in_reading_order, lambda {
    order(Arel.sql('people.sortkey COLLATE "C", people.last_name_kana COLLATE "C", ' \
                   'people.sortkey2 COLLATE "C", people.first_name_kana COLLATE "C", ' \
                   'people.last_name COLLATE "C", people.first_name COLLATE "C", people.id'))
  }

  # 非公開作品を持つ人物をカナ先頭でフィルタし、読みの順 (in_reading_order) で返す。
  # komadome の作家別索引 (作業中) で利用。
  # 人物は 1 回だけ返す。作品との結合と DISTINCT ではなく、副問い合わせで絞る
  # (DISTINCT は、並び順に使う式 (COLLATE を付けた列) が SELECT にないと使えない)。
  scope :with_unpublished_works_by_kana, lambda { |char|
    with_name_firstchar(char)
      .where(id: WorkPerson.where(work_id: Work.unpublished.select(:id)).select(:person_id))
      .in_reading_order
  }

  def other_people
    other_person_ids = BasePerson.where(person_id: id).pluck(:original_person_id) +
                       BasePerson.where(original_person_id: id).pluck(:person_id)
    Person.where(id: other_person_ids)
  end

  def other_base_people
    other_person_ids = BasePerson.where(person_id: id).pluck(:original_person_id)
    Person.where(id: other_person_ids)
  end

  def copyright?
    copyright_flag
  end

  def copyright_text
    copyright_flag ? '有' : '無'
  end

  def copyright_flag_name
    copyright_flag ? 'あり' : 'なし'
  end

  def name
    "#{last_name} #{first_name}"
  end

  def name_kana
    "#{last_name_kana} #{first_name_kana}"
  end

  # "姓, 名" (英字)。どちらもなければ (nil でも空文字列でも) nil: 図書カードは「ローマ字表記」の行を出さない。
  def name_en
    "#{last_name_en}, #{first_name_en}" if last_name_en.present? || first_name_en.present?
  end

  def published_works
    Work.joins(:work_people).published.where(work_people: { person_id: id })
  end

  def unpublished_works
    Work.joins(:work_people).unpublished.where(work_people: { person_id: id })
  end

  private

  def set_sortkey
    self.sortkey = Kana.convert_sortkey(last_name_kana) if sortkey.blank?
    self.sortkey2 = Kana.convert_sortkey(first_name_kana) if sortkey2.blank?
  end
end
