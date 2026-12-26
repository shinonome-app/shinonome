# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::ReceiptForm do
  def form_with(params)
    Admin::ReceiptForm.new(params, receipt: Receipt.new)
  end

  describe '#search_similar_workers' do
    let!(:aozora) { create(:worker, name: '青空 太郎', name_kana: 'あおぞら たろう') }

    before { create(:worker, name: '山田 花子', name_kana: 'やまだ はなこ') }

    it '名前か読みが似ている耕作員を返す' do
      expect(form_with(worker_name: '青空', worker_kana: 'あおぞら').search_similar_workers).to contain_exactly(aozora)
    end

    it '読みが空でも、全員を返さない' do
      expect(form_with(worker_name: '青空', worker_kana: '').search_similar_workers).to contain_exactly(aozora)
    end

    it '括弧などの記号が入っていてもエラーにならない' do
      expect(form_with(worker_name: '青空(太郎', worker_kana: '').search_similar_workers).to be_empty
    end
  end

  describe '#search_similar_people' do
    let!(:natsume) { create(:person, last_name: '夏目', last_name_kana: 'なつめ', first_name: '漱石', first_name_kana: 'そうせき') }
    let!(:mori) { create(:person, last_name: '森', last_name_kana: 'もり', first_name: '鴎外', first_name_kana: 'おうがい') }

    it '姓か姓読みが似ている人物を返す' do
      expect(form_with(last_name: '夏目', last_name_kana: '').search_similar_people).to contain_exactly(natsume)
    end

    it '名があれば、名が似ている人物も返す' do
      form = form_with(last_name: '夏目', last_name_kana: 'なつめ', first_name: '鴎外', first_name_kana: '')
      expect(form.search_similar_people).to contain_exactly(natsume, mori)
    end

    it '姓も姓読みもなければ、名があっても探さない' do
      expect(form_with(last_name: '', last_name_kana: '', first_name: '漱石').search_similar_people).to be_empty
    end
  end
end
