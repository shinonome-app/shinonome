# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ApplicationRecord do
  describe '.containing_any' do
    let!(:aozora) { create(:worker, name: '青空 太郎', name_kana: 'あおぞら たろう') }
    let!(:yamada) { create(:worker, name: '山田(仮) 花子', name_kana: 'やまだ はなこ') }
    let!(:smith) { create(:worker, name: 'John Smith', name_kana: 'じょん すみす') }

    it 'どれかの列が文字列を含むレコードを返す' do
      expect(Worker.containing_any(name: '青空', name_kana: 'やまだ')).to contain_exactly(aozora, yamada)
    end

    it '空の条件は無視する（全件に一致させない）' do
      expect(Worker.containing_any(name: '青空', name_kana: '')).to contain_exactly(aozora)
      expect(Worker.containing_any(name: nil, name_kana: 'すみす')).to contain_exactly(smith)
    end

    it 'すべて空なら 1 件も返さない' do
      expect(Worker.containing_any(name: '', name_kana: nil)).to be_empty
    end

    it '正規表現や LIKE の記号は、ただの文字として扱う' do
      expect(Worker.containing_any(name: '山田(仮', name_kana: nil)).to contain_exactly(yamada)
      expect(Worker.containing_any(name: '%', name_kana: nil)).to be_empty
      expect(Worker.containing_any(name: '.*', name_kana: nil)).to be_empty
    end

    it '大文字と小文字を区別しない' do
      expect(Worker.containing_any(name: 'john', name_kana: nil)).to contain_exactly(smith)
    end
  end
end
