# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Kana do
  describe '.convert_sortkey' do
    context '正しいひらがなが与えられた場合' do
      it 'ひらがなを返す' do
        expect(Kana.convert_sortkey('あかさたな')).to eq 'あかさたな'
        expect(Kana.convert_sortkey('あがざだなぱっ')).to eq 'あかさたなはつ'
      end
    end

    context 'ひらがな以外を含んだ文字列が与えられた場合' do
      it 'ひらがなのみを返す' do
        expect(Kana.convert_sortkey('ジュウシマツ')).to eq 'しゆうしまつ'
        expect(Kana.convert_sortkey('雨はー降ってる？')).to eq 'はあつてる'
      end

      it '「ヴ」と「ゔ」は「う」にする' do
        expect(Kana.convert_sortkey('ヴェニスにしす')).to eq 'うえにすにしす'
        expect(Kana.convert_sortkey('ダニューヴのはなよめ')).to eq 'たにゆううのはなよめ'
        expect(Kana.convert_sortkey('ゔぇにす')).to eq 'うえにす'
      end

      it '半角カタカナは取り除く' do
        expect(Kana.convert_sortkey('ｶﾞｰﾄﾞとあめ')).to eq 'とあめ'
      end

      it '文字を合成していない濁音 (NFD) は、清音にする' do
        expect(Kana.convert_sortkey("か\u3099き\u3099")).to eq 'かき'
      end
    end

    context '空の値が与えられた場合' do
      it '空文字列を返す' do
        expect(Kana.convert_sortkey(nil)).to eq ''
        expect(Kana.convert_sortkey('')).to eq ''
      end
    end

    it '引数の文字列を書き換えない' do
      kana = +'ジュウシマツ'
      Kana.convert_sortkey(kana)

      expect(kana).to eq 'ジュウシマツ'
    end
  end

  describe '.from_kana' do
    context '正しいひらがなが与えられた場合' do
      it 'Kanaオブジェクトを返す' do
        expect(Kana.from_kana('あ').to_symbol_and_index).to eq [:a, 0]
        expect(Kana.from_kana('い').to_symbol_and_index).to eq [:a, 1]
        expect(Kana.from_kana('く').to_symbol_and_index).to eq [:ka, 2]
        expect(Kana.from_kana('よ').to_symbol_and_index).to eq [:ya, 2]
        expect(Kana.from_kana(nil).to_symbol_and_index).to eq [:zz, 0]
      end
    end
  end

  describe 'かなのページへの振り分け (現行サイトの規則)' do
    it '濁音、半濁音、カタカナで始まる読みは、清音のひらがなのページ' do
      expect(Kana.of_sortkey('はなし')).to eq 'は'
      expect(Kana.of_sortkey('ぱんとまいむ')).to eq 'は'
      expect(Kana.of_sortkey('ぶるーへろん')).to eq 'ふ'
      expect(Kana.of_sortkey('メーテーのあさ')).to eq 'め'
      expect(Kana.of_sortkey('ヴエニス')).to eq 'う'
    end

    it '先頭のかぎ括弧は読み飛ばす' do
      expect(Kana.of_sortkey('「うえにすにしす」かいせつ')).to eq 'う'
      expect(Kana.of_sortkey('『“ちやありい')).to eq 'ち'
    end

    it 'どのかなでも始まらない読みは「その他」(nil)' do
      expect(Kana.of_sortkey('ABC')).to be_nil
      expect(Kana.of_sortkey('っ')).to be_nil
      expect(Kana.of_sortkey('「')).to be_nil
      expect(Kana.of_sortkey('')).to be_nil
      expect(Kana.of_sortkey(nil)).to be_nil
    end

    it '読みの全体からページを決められる (.from_kana)' do
      expect(Kana.from_kana('ぱんとまいむ').to_symbol_and_index).to eq [:ha, 0]
      expect(Kana.from_kana('「うえにすにしす」かいせつ').to_symbol_and_index).to eq [:a, 2]
      expect(Kana.from_kana('ABC').to_symbol_and_index).to eq [:zz, 0]
    end

    it 'ページの正規表現は、旧システムの getKanaQuery と同じ' do
      expect(Kana.sortkey_pattern('は')).to eq '^[“「『]*[はばぱハバパ]'
      expect(Kana.sortkey_pattern('う')).to eq '^[“「『]*[うウヴ]'
      expect(Kana.sortkey_pattern('他')).to be_nil
    end

    it 'ページのあるかなは、すべて正規表現を持つ' do
      Kana.each_sym_and_char do |sym, char|
        next if sym == :zz

        expect(Kana.sortkey_pattern(char)).to be_present, sym.to_s
      end
    end

    it '.sortkey_filter は、かなのページなら一致するもの、「その他」と空なら一致しないもの' do
      expect(Kana.sortkey_filter('は')).to eq ['^[“「『]*[はばぱハバパ]', true]
      expect(Kana.sortkey_filter('その他')).to eq [Kana::ANY_KANA_PATTERN, false]
      expect(Kana.sortkey_filter(nil)).to eq [Kana::ANY_KANA_PATTERN, false]
    end

    it '.sortkey_filter は、ページのない文字なら、その文字で始まるもの (正規表現の記号は文字として扱う)' do
      expect(Kana.sortkey_filter('A')).to eq ['^A', true]
      expect(Kana.sortkey_filter('.')).to eq ['^\\.', true]
    end
  end

  describe '.from_string' do
    context '文字列が与えられた場合' do
      it 'Kanaオブジェクトを返す' do
        expect(Kana.from_string('a').to_char).to eq 'あ'
        expect(Kana.from_string('i').to_char).to eq 'い'
        expect(Kana.from_string('ku').to_char).to eq 'く'
        expect(Kana.from_string('yo').to_char).to eq 'よ'
        expect(Kana.from_string('zz').to_char).to eq nil
      end
    end
  end

  describe '#to_chars' do
    context '正しいシンボルが与えられた場合' do
      it '配列を返す' do
        expect(Kana.new(:a).to_chars).to eq %w[あ い う え お]
        expect(Kana.new(:ka).to_chars).to eq %w[か き く け こ]
        expect(Kana.new(:wa).to_chars).to eq %w[わ を ん]
        expect(Kana.new(:zz).to_chars).to eq []
      end
    end

    context '正しくないシンボルが与えられた場合' do
      it '例外をあげる' do
        expect { Kana.new(:foo).to_chars }.to raise_error(Kana::Error)
        expect { Kana.new(:mi).to_chars }.to raise_error(Kana::Error)
      end
    end
  end
end
