# frozen_string_literal: true

# == Schema Information
#
# Table name: news_entries
#
#  id           :bigint           not null, primary key
#  body         :text             not null
#  flag         :boolean          default(FALSE), not null
#  published_on :date
#  title        :text             not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#

# そらもよう
class NewsEntry < ApplicationRecord
  scope :published, ->(date = Time.zone.today) { where(published_on: ..date) }

  scope :topics, ->(date = Time.zone.today) { where('published_on <= ? and flag = true', date) }

  # 一覧での並び順。現行サイト (www.aozora.gr.jp) と同じ: 公開日の新しい順。同じ公開日のものは、
  # あとから書いたもの (id の大きいもの) が先 (旧システムの「order by opendate desc, id desc」)。
  # komadome-rs の export の SQL (news.sql, top_topics.sql, top_latest_news.sql) と同じ規則。変えるときは両方を変える。
  scope :newest_first, -> { order(published_on: :desc, id: :desc) }

  validates :title, :body, presence: true

  def anchor
    format('%06d', id)
  end

  # この記事が載っているページのファイル名。現行サイトと同じく、今年の記事は soramoyouindex.html に、
  # 過去の年の記事は soramoyouYYYY.html にある (旧システムの update_main.php)。年が変わると、
  # 前の年の記事は年別のページへ移る。komadome-rs の site_paths::soramoyou_page_filename と同じ規則。
  def page_filename(today = Time.zone.today)
    current_year?(today) ? 'soramoyouindex.html' : "soramoyou#{published_on.year}.html"
  end

  def current_year?(today = Time.zone.today)
    published_on.year == today.year
  end
end
