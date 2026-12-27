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

require 'rails_helper'

RSpec.describe NewsEntry do
  describe '.newest_first' do
    it '公開日の新しい順。同じ公開日のものは、あとから書いたもの (id の大きいもの) が先' do
      older = create(:news_entry, published_on: Date.new(2026, 5, 1))
      same_day_first = create(:news_entry, published_on: Date.new(2026, 6, 1))
      same_day_second = create(:news_entry, published_on: Date.new(2026, 6, 1))

      expect(NewsEntry.where(id: [older, same_day_first, same_day_second]).newest_first)
        .to eq([same_day_second, same_day_first, older])
    end
  end

  describe '#page_filename' do
    include ActiveSupport::Testing::TimeHelpers

    let(:news_entry) { build(:news_entry, published_on: Date.new(2026, 8, 23)) }

    it '今年の記事は soramoyouindex.html に載る (現行サイトと同じ)' do
      expect(news_entry.page_filename(Date.new(2026, 12, 31))).to eq('soramoyouindex.html')
    end

    it '年が変わると、前の年の記事は年別のページへ移る' do
      expect(news_entry.page_filename(Date.new(2027, 1, 1))).to eq('soramoyou2026.html')
    end

    it '日付を渡さなければ今日で判断する' do
      travel_to(Time.zone.local(2026, 12, 31, 12)) { expect(news_entry.page_filename).to eq('soramoyouindex.html') }
      travel_to(Time.zone.local(2027, 1, 1, 0, 5)) { expect(news_entry.page_filename).to eq('soramoyou2026.html') }
    end
  end
end
