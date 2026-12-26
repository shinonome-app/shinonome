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

require 'rails_helper'

RSpec.describe Person do
  describe 'url' do
    subject { build(:person) }

    it_behaves_like 'an http url attribute'
  end

  describe '#name_en' do
    it '姓と名の英字を「姓, 名」でつなぐ (片方だけでもよい)' do
      expect(build(:person, last_name_en: 'Natsume', first_name_en: 'Soseki').name_en).to eq('Natsume, Soseki')
      expect(build(:person, last_name_en: 'Homer', first_name_en: nil).name_en).to eq('Homer, ')
    end

    it 'どちらもなければ nil (空文字列でも)' do
      expect(build(:person, last_name_en: nil, first_name_en: nil).name_en).to be_nil
      expect(build(:person, last_name_en: '', first_name_en: '').name_en).to be_nil
    end
  end

  describe '.in_reading_order' do
    it '現行サイトと同じ読みの順に並べる (sortkey が同じなら、姓読みを sortkey2 より先に比べる)' do
      iba = create(:person, last_name: '伊庭', last_name_kana: 'いば', sortkey: 'いは',
                            first_name: '心猿', first_name_kana: 'しんえん', sortkey2: 'しんえん')
      iha = create(:person, last_name: '伊波', last_name_kana: 'いは', sortkey: 'いは',
                            first_name: '普猷', first_name_kana: 'ふゆう', sortkey2: 'ふゆう')

      expect(Person.where(id: [iba, iha]).in_reading_order).to eq([iha, iba])
    end

    it 'DB のロケールによらず、文字コードの順に並べる (ひらがな、カタカナの順)' do
      katakana = create(:person, sortkey: 'アンデルセン')
      later = create(:person, sortkey: 'はやし')
      first = create(:person, sortkey: 'あくたかわ')

      expect(Person.where(id: [katakana, later, first]).in_reading_order).to eq([first, later, katakana])
    end

    it '読みがすべて同じ人物は、姓、名、id の順に並べる' do
      reading = { last_name_kana: 'いとう', sortkey: 'いとう', first_name: '六郎', first_name_kana: 'ろくろう', sortkey2: 'ろくろう' }
      ito_fuji = create(:person, last_name: '伊藤', **reading)
      ito_higashi = create(:person, last_name: '伊東', **reading)
      ito_higashi_later = create(:person, last_name: '伊東', **reading)

      people = Person.where(id: [ito_fuji, ito_higashi, ito_higashi_later]).in_reading_order
      expect(people).to eq([ito_higashi, ito_higashi_later, ito_fuji])
    end
  end

  describe '.with_name_firstchar' do
    it 'かなのページには、濁音、カタカナで始まる読みも載る。「その他」は、かな以外' do
      plain = create(:person, sortkey: 'はやし')
      voiced = create(:person, sortkey: 'バニヤン')
      not_kana = create(:person, sortkey: '100ねん')

      expect(Person.with_name_firstchar('は')).to contain_exactly(plain, voiced)
      expect(Person.with_name_firstchar('その他')).to contain_exactly(not_kana)
    end
  end

  describe '.with_unpublished_works_by_kana' do
    it '作業中の作品を持つ人物を、読みの順で、重複なく返す' do
      iba = create(:person, last_name: '伊庭', last_name_kana: 'いば', sortkey: 'いは', sortkey2: 'しんえん')
      iha = create(:person, last_name: '伊波', last_name_kana: 'いは', sortkey: 'いは', sortkey2: 'ふゆう')
      published_only = create(:person, last_name: '井上', last_name_kana: 'いのうえ', sortkey: 'いのうえ')
      [iba, iba, iha].each { |person| create(:work_person, person:, work: create(:work, work_status_id: 3), role_id: 1) }
      create(:work_person, person: published_only, work: create(:work, work_status_id: 1, started_on: 1.year.ago), role_id: 1)

      expect(Person.with_unpublished_works_by_kana('い').where(id: [iba, iha, published_only])).to eq([iha, iba])
    end
  end
end
