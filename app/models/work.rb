# frozen_string_literal: true

# == Schema Information
#
# Table name: works
#
#  id                    :bigint           not null, primary key
#  author_display_name   :text
#  collection            :text
#  collection_kana       :text
#  copyright_flag        :boolean          default(FALSE), not null
#  description           :text
#  first_appearance      :text
#  note                  :text
#  original_title        :text
#  sortkey               :text
#  started_on            :date             not null
#  subtitle              :text
#  subtitle_kana         :text
#  title                 :text             not null
#  title_kana            :text
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  description_person_id :bigint
#  kana_type_id          :bigint           not null
#  user_id               :bigint           not null
#  work_status_id        :bigint           not null
#
# Indexes
#
#  index_works_on_kana_type_id    (kana_type_id)
#  index_works_on_user_id         (user_id)
#  index_works_on_work_status_id  (work_status_id)
#
# Foreign Keys
#
#  fk_rails_...  (kana_type_id => kana_types.id)
#  fk_rails_...  (work_status_id => work_statuses.id)
#

# published_onは不要かも？

# 作品
class Work < ApplicationRecord
  has_many :work_sites, dependent: :destroy
  has_many :sites, through: :work_sites
  has_many :work_people, dependent: :destroy
  has_many :people, through: :work_people
  has_many :work_workers, dependent: :destroy
  has_many :workers, through: :work_workers
  has_many :workfiles, dependent: :destroy

  has_many :bibclasses, dependent: :destroy
  has_many :original_books, dependent: :destroy

  has_one :work_secret,
          class_name: 'Shinonome::WorkSecret',
          required: true,
          dependent: :destroy

  accepts_nested_attributes_for :work_secret, update_only: true

  belongs_to :user, class_name: 'Shinonome::User'
  belongs_to :kana_type
  belongs_to :work_status

  # created_at はUTC保存だが、JST基準で検索する
  scope :with_year_and_status, lambda { |year, status|
    where(created_at: Time.zone.local(year.to_i).all_year, work_status_id: status)
  }

  scope :with_creator_firstchar, lambda { |char|
    joins(:people).where('(people.sortkey ~ ?) = ?', *Kana.sortkey_filter(char))
  }

  scope :with_title_firstchar, lambda { |char|
    where('(sortkey ~ ?) = ?', *Kana.sortkey_filter(char))
  }

  scope :published, ->(date = Time.zone.today) { where('work_status_id = 1 AND started_on <= ?', date) }
  scope :unpublished, ->(date = Time.zone.today) { where('work_status_id in (3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15) OR (work_status_id = 1 AND started_on > ?)', date) }
  scope :not_proofread, -> { where('work_status_id in (5, 6)') }

  # 一覧での並び順。現行サイト (www.aozora.gr.jp) と同じ、読みの順:
  # sortkey、作品名読み、副題読み (副題読みのないものが先)。最後は id で決める。
  # komadome-rs の export の SQL (work_indexes.sql など) と同じ規則。変えるときは両方を変える。
  # 文字列は、DB のロケールによらず、文字コードの順に並べる (COLLATE "C")。本番の DB は LOCALE 'C' で、
  # 現行サイトと並びが合うことを確かめたのもこの順。付けないと、ロケールの違う DB (CI の Postgres、
  # db:create で作った DB) では、濁音、カタカナ、記号で始まる読みの位置が変わる。
  scope :in_reading_order, lambda {
    order(Arel.sql('works.sortkey COLLATE "C", works.title_kana COLLATE "C", ' \
                   'works.subtitle_kana COLLATE "C" NULLS FIRST, works.id'))
  }

  scope :without_authors, lambda {
    left_outer_joins(:work_people)
      .group('works.id')
      .having('COUNT(CASE WHEN work_people.role_id = 1 THEN 1 END) = 0')
  }

  before_validation :set_sortkey

  validates :title_kana, presence: true
  validates :title, presence: true
  validates :copyright_flag, inclusion: { in: [true, false] }
  validates :kana_type_id, presence: true # rubocop:disable Rails/RedundantPresenceValidationOnBelongsTo
  validates :kana_type_id, inclusion: { in: [1, 2, 3, 4, 99] }, if: -> { kana_type_id.present? }
  validates :started_on, presence: true
  validates :work_status_id, presence: true # rubocop:disable Rails/RedundantPresenceValidationOnBelongsTo
  validates :work_status_id, inclusion: { in: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15] }, if: -> { work_status_id.present? }

  def self.copyrighted_count
    published
      .joins(:people)
      .where(people: { copyright_flag: true })
      .distinct.count
  end

  def self.non_copyrighted_count
    published
      .joins(:people)
      .group('works.id')
      .having('bool_and(people.copyright_flag = false)')
      .distinct.pluck('works.id').size
  end

  def self.latest_published(year: nil, until_date: Time.zone.today)
    year ||= until_date.year

    Work.where('work_status_id = 1 AND started_on IS NOT NULL AND extract(year from started_on) = ? AND started_on <= ?', year, until_date)
  end

  def copyright?
    people.any? { |person| person.copyright? }
  end

  def noncopyright?
    people.all? { |person| !person.copyright? }
  end

  def copyright_flag_name
    copyright_flag ? 'あり' : 'なし'
  end

  def proofread_waiting_inspected?
    work_status_id == 5
  end

  def proofread_reserved_inspected!
    self.work_status_id = 7
    save!
  end

  def proofread_reserved!
    self.work_status_id = 8
    save!
  end

  # 最初の著者: 著者 (role 1) のうち、人物 ID が最小の人物。現行サイト (www.aozora.gr.jp) と同じ決め方で、
  # 図書カードの URL (/cards/<最初の著者>/card<作品>.html) と、ファイルの置き場所 (card_person_id) を決める。
  # komadome-rs の export の SQL も同じ規則 (その docs/sql.md の「著者」の定義)。変えるときは両方を変える。
  def first_author
    work_people.where(role_id: 1).order(:person_id, :id).first&.person
  end

  def kana_type_name
    kana_type&.name
  end

  def card_person_id
    return nil unless first_author

    format('%06d', first_author.id)
  end

  def first_teihon
    original_books.where(booktype: 1).first
  end

  def first_oyahon
    original_books.where(booktype: 2).first
  end

  # 一覧の 1 つの欄につなぐ名前。現行サイト (www.aozora.gr.jp) と同じく、人物は人物 ID の順、耕作員は耕作員 ID の順に
  # 並べる (登録の順ではない)。komadome-rs の export の SQL も同じ規則。変えるときは両方を変える。
  # with_id: true にすると「名前(人物ID)」の形になる (作業中の一覧で使う)。

  # 〜_names は名前の配列 (一覧ページは 1 人ずつ行を分けて出す)、〜_text はそれをつないだ文字列。

  # 著者名
  def author_names(with_id: false)
    people_names(people_with_role { |role_id| role_id == 1 }, with_id:)
  end

  # 著者基本名: 著者ごとの基本人物 (別名の人物の、もとの名前)。基本人物のない著者は飛ばす
  def base_author_names(with_id: false)
    people_names(people_with_role { |role_id| role_id == 1 }.filter_map(&:original_person), with_id:)
  end

  # 翻訳者名等: 著者以外の全員 (翻訳者、校訂者、編者など)
  def non_author_names(with_id: false)
    people_names(people_with_role { |role_id| role_id != 1 }, with_id:)
  end

  def inputer_names
    work_workers.where(worker_role_id: 1).order(:worker_id, :id).map { |bw| bw.worker.name }
  end

  def proofreader_names
    work_workers.where(worker_role_id: 2).order(:worker_id, :id).map { |bw| bw.worker.name }
  end

  def author_text(with_id: false)
    author_names(with_id:).join(', ')
  end

  def base_author_text(with_id: false)
    base_author_names(with_id:).join(', ')
  end

  def translator_text
    people_names(people_with_role { |role_id| role_id == 2 }).join(', ')
  end

  def non_author_text(with_id: false)
    non_author_names(with_id:).join(', ')
  end

  def inputer_text
    inputer_names.join('、')
  end

  def proofreader_text
    proofreader_names.join('、')
  end

  def workfile
    workfiles.order(id: :desc).last
  end

  def updated_at_text
    updated_at.strftime('%Y年%m月%d日').gsub('年0', '年').gsub('月0', '月')
  end

  def card_url
    "https://www.aozora.gr.jp/cards/#{card_person_id}/card#{id}.html"
  end

  # 図書カードに載せる関連サイト。現行サイトと同じく、作品の関連サイトに、作品の人物 (役割を問わない) の
  # 関連サイトを加える。同じサイトは 1 回だけ。並びは、作品のサイト (登録順) のあとに、人物のサイト (登録順)。
  # komadome-rs の export (cards_work_sites.sql) と同じ規則。変えるときは両方を変える。
  def card_sites
    own = sites.order('work_sites.id').to_a
    of_people = Site.joins(:person_sites)
                    .where(person_sites: { person_id: work_people.select(:person_id) })
                    .order('person_sites.id').to_a
    (own + of_people).uniq
  end

  def xhtml_link
    workfiles.find { |workfile| workfile.html? }
  end

  # 図書カードの「いますぐ…版で読む」に並べるファイル: HTML と XHTML のすべて。
  # 現行サイトと同じく、ファイル種別、id の順 (HTML が XHTML より先)。komadome-rs と同じ規則。
  def html_workfiles
    workfiles.select(&:html?).sort_by { |workfile| [workfile.filetype_id, workfile.id] }
  end

  def full_title
    if subtitle.present?
      "#{title} #{subtitle}"
    else
      title
    end
  end

  # 旧システムのlink.jsタグを除去したnoteを返す
  # DBには <div id="link"></div><script...src="../link.js"></script> が残っているが、
  # 新システムではLinkComponentで同等の機能を実装しているため除去する
  def note_without_link_tag
    return nil if note.nil?

    # id=link" (引用符欠け) と id="link" (正常) の両パターンに対応
    # <br>, <br/>, <br /> のいずれにも対応
    note.gsub(%r{(<br\s*/?>)?<div id=?"?link"?></div><script[^>]*src="[^"]*link\.js"[^>]*></script>}, '')
  end

  private

  # 役割が条件に合う人物を、人物 ID の順で返す
  def people_with_role
    work_people.select { |wp| yield(wp.role_id) }.sort_by { |wp| [wp.person_id, wp.id] }.map(&:person)
  end

  def people_names(people, with_id: false)
    people.map { |person| with_id ? "#{person.name}(#{person.id})" : person.name }
  end

  def set_sortkey
    self.sortkey = Kana.convert_sortkey(title_kana) if sortkey.blank?
  end
end
