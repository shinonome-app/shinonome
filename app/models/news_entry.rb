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
end
