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

require 'rails_helper'

RSpec.describe Work do
  describe '#full_title' do
    context 'no subtitle' do
      let(:work) { create(:work, title: '作品名123', subtitle: nil) }

      it 'is just title' do
        expect(work.full_title).to eq '作品名123'
      end
    end

    context 'with subtitle' do
      let(:work) { create(:work, title: '作品名123', subtitle: '副題abc') }

      it 'is title and subtitle' do
        expect(work.full_title).to eq '作品名123 副題abc'
      end
    end
  end

  describe '#note_without_link_tag' do
    let(:link_tag) { '<div id="link"></div><script type="text/javascript" src="../link.js"></script>' }
    let(:link_tag_broken) { '<div id=link"></div><script type="text/javascript" src="../link.js"></script>' }

    context 'noteがnilの場合' do
      let(:work) { create(:work, note: nil) }

      it 'nilを返す' do
        expect(work.note_without_link_tag).to be_nil
      end
    end

    context 'noteにlink.jsタグが含まれない場合' do
      let(:work) { create(:work, note: '備考テキスト') }

      it 'noteをそのまま返す' do
        expect(work.note_without_link_tag).to eq '備考テキスト'
      end
    end

    context 'noteに<br>付きのlink.jsタグが含まれる場合' do
      let(:work) { create(:work, note: "備考テキスト<br>#{link_tag}") }

      it 'link.jsタグを除去する' do
        expect(work.note_without_link_tag).to eq '備考テキスト'
      end
    end

    context 'noteに<br />付きのlink.jsタグが含まれる場合' do
      let(:work) { create(:work, note: "備考テキスト<br />#{link_tag}") }

      it 'link.jsタグを除去する' do
        expect(work.note_without_link_tag).to eq '備考テキスト'
      end
    end

    context 'noteに<br/>付きのlink.jsタグが含まれる場合' do
      let(:work) { create(:work, note: "備考テキスト<br/>#{link_tag}") }

      it 'link.jsタグを除去する' do
        expect(work.note_without_link_tag).to eq '備考テキスト'
      end
    end

    context 'noteにbrなしのlink.jsタグが含まれる場合' do
      let(:work) { create(:work, note: "備考テキスト#{link_tag}") }

      it 'link.jsタグを除去する' do
        expect(work.note_without_link_tag).to eq '備考テキスト'
      end
    end

    context 'noteに引用符欠けのlink.jsタグが含まれる場合' do
      let(:work) { create(:work, note: "備考テキスト<br>#{link_tag_broken}") }

      it 'link.jsタグを除去する' do
        expect(work.note_without_link_tag).to eq '備考テキスト'
      end
    end

    context 'noteにlink.jsタグが二重に含まれる場合' do
      let(:work) { create(:work, note: "備考テキスト<br>#{link_tag_broken}<br>#{link_tag}") }

      it '両方のlink.jsタグを除去する' do
        expect(work.note_without_link_tag).to eq '備考テキスト'
      end
    end
  end

  describe '.with_year_and_status' do
    # JST 2025-01-01 00:30 = UTC 2024-12-31 15:30。UTC基準だと2024年に判定されてしまう。
    let(:work) { create(:work, work_status_id: 1, created_at: Time.zone.local(2025, 1, 1, 0, 30)) }

    it 'JSTの年で作品を絞り込む' do
      expect(Work.with_year_and_status('2025', 1)).to include(work)
    end

    it 'UTC上は前年でも、JSTの年が異なれば含めない' do
      expect(Work.with_year_and_status('2024', 1)).not_to include(work)
    end

    it '状態(work_status_id)でも絞り込む' do
      expect(Work.with_year_and_status('2025', 2)).not_to include(work)
    end
  end

  describe 'work_status_id の検証' do
    it '校了(点検前)/校正受領/公開保留(13,14,15)も保存できる' do
      [13, 14, 15].each do |status_id|
        work = build(:work, work_status_id: status_id)
        expect(work).to be_valid, "work_status_id=#{status_id} が無効と判定された"
      end
    end

    it '未定義の状態(16)は無効' do
      # factory の after(:build) が work_secret を作るため、有効な状態で build してから
      # work_status_id を未定義値に上書きして検証する。
      work = build(:work)
      work.work_status_id = 16
      expect(work).not_to be_valid
    end
  end

  describe '一覧の欄につなぐ名前' do
    let(:work) { create(:work) }
    # 人物 ID は author < alias_author < translator < editor。登録は ID の逆順
    let!(:author) { create(:person, last_name: '泉', first_name: '鏡花') }
    let!(:alias_author) { create(:person, last_name: '泉', first_name: '鏡太郎') }
    let!(:translator) { create(:person, last_name: '森', first_name: '鴎外') }
    let!(:editor) { create(:person, last_name: '吉田', first_name: '精一') }

    before do
      create(:base_person, person: alias_author, original_person: author)
      create(:work_person, work:, person: editor, role_id: 4)
      create(:work_person, work:, person: translator, role_id: 2)
      create(:work_person, work:, person: alias_author, role_id: 1)
      create(:work_person, work:, person: author, role_id: 1)
      work.reload
    end

    it '著者名は、人物 ID の順 (登録の順ではない)' do
      expect(work.author_text).to eq('泉 鏡花, 泉 鏡太郎')
      expect(work.author_text(with_id: true)).to eq("泉 鏡花(#{author.id}), 泉 鏡太郎(#{alias_author.id})")
    end

    it '著者基本名は、基本人物のある著者の分だけ' do
      expect(work.base_author_text).to eq('泉 鏡花')
      expect(work.base_author_text(with_id: true)).to eq("泉 鏡花(#{author.id})")
    end

    it '翻訳者名等は、著者以外の全員を人物 ID の順で' do
      expect(work.non_author_text).to eq('森 鴎外, 吉田 精一')
      expect(work.non_author_text(with_id: true)).to eq("森 鴎外(#{translator.id}), 吉田 精一(#{editor.id})")
      expect(work.translator_text).to eq('森 鴎外')
    end

    it '入力者、校正者は、耕作員 ID の順 (登録の順ではない)' do
      first, second, proofreader = create_list(:worker, 3)
      create(:work_worker, work:, worker: second, worker_role_id: 1)
      create(:work_worker, work:, worker: first, worker_role_id: 1)
      create(:work_worker, work:, worker: proofreader, worker_role_id: 2)

      expect(work.inputer_text).to eq("#{first.name}、#{second.name}")
      expect(work.proofreader_text).to eq(proofreader.name)
    end
  end

  describe '#card_sites' do
    it '作品のサイト (登録順) のあとに、作品の人物のサイトを、重複なく返す' do
      work = create(:work)
      author = create(:person)
      translator = create(:person)
      create(:work_person, work:, person: author, role_id: 1)
      create(:work_person, work:, person: translator, role_id: 2)
      translator_site, second_own, first_own = create_list(:site, 3)
      create(:work_site, work:, site: first_own)
      create(:work_site, work:, site: second_own)
      create(:person_site, person: author, site: first_own)
      create(:person_site, person: translator, site: translator_site)
      create(:person_site, person: create(:person), site: create(:site))

      expect(work.card_sites).to eq([first_own, second_own, translator_site])
    end

    it 'サイトがなければ空' do
      expect(create(:work, :with_person).card_sites).to eq([])
    end
  end

  describe '#html_workfiles' do
    it 'HTML と XHTML のファイルを、種別、id の順で返す (テキストは含まない)' do
      work = create(:work, :with_person)
      xhtml = create(:workfile, :xhtml, work:)
      html = create(:workfile, work:, filetype: Filetype.find(3), compresstype: Compresstype.find(1))
      create(:workfile, :zip, work:)

      expect(work.reload.html_workfiles).to eq([html, xhtml])
      expect(work.html_workfiles.map(&:html_label)).to eq(%w[HTML XHTML])
    end
  end

  describe '#first_author' do
    it '著者のうち、人物 ID が最小の人物を返す (登録の順ではない)' do
      work = create(:work)
      older = create(:person)
      newer = create(:person)
      translator = create(:person)
      create(:work_person, work:, person: newer, role_id: 1)
      create(:work_person, work:, person: older, role_id: 1)
      create(:work_person, work:, person: translator, role_id: 2)

      expect(older.id).to be < newer.id
      expect(work.first_author).to eq(older)
      expect(work.card_person_id).to eq(format('%06d', older.id))
    end

    it '著者がいなければ nil (翻訳者だけの作品)' do
      work = create(:work)
      create(:work_person, work:, person: create(:person), role_id: 2)

      expect(work.first_author).to be_nil
      expect(work.card_person_id).to be_nil
    end
  end

  describe '.unpublished' do
    it '入力取り消し(12)も作業中(unpublished)に含む (現行サイトが作業中の一覧に載せている)' do
      work = create(:work, work_status_id: 12)
      expect(Work.unpublished).to include(work)
    end

    it '非公開(2)は作業中に含まない' do
      work = create(:work, work_status_id: 2)
      expect(Work.unpublished).not_to include(work)
    end

    it '公開保留(15)も作業中(unpublished)に含む' do
      work = create(:work, work_status_id: 15)
      expect(Work.unpublished).to include(work)
    end

    it '校了(点検前)(13)・校正受領(14)も作業中に含む' do
      w13 = create(:work, work_status_id: 13)
      w14 = create(:work, work_status_id: 14)
      expect(Work.unpublished).to include(w13, w14)
    end
  end

  describe '.with_title_firstchar' do
    let!(:plain) { create(:work, sortkey: 'はなし') }
    let!(:half_voiced) { create(:work, sortkey: 'ぱんとまいむ') }
    let!(:katakana) { create(:work, sortkey: 'ハイカラ') }
    let!(:quoted) { create(:work, sortkey: '「はる」かいせつ') }
    let!(:other_kana) { create(:work, sortkey: 'ひかり') }
    let!(:not_kana) { create(:work, sortkey: '100ねん') }

    it 'かなのページには、濁音、半濁音、カタカナ、かぎ括弧つきで始まる読みも載る (現行サイトと同じ)' do
      expect(Work.with_title_firstchar('は')).to contain_exactly(plain, half_voiced, katakana, quoted)
      expect(Work.with_title_firstchar('ひ')).to contain_exactly(other_kana)
    end

    it '「その他」と空は、かな以外で始まる読み' do
      expect(Work.with_title_firstchar('その他')).to contain_exactly(not_kana)
      expect(Work.with_title_firstchar(nil)).to contain_exactly(not_kana)
    end

    it 'sortkey のない作品は、どのページにも載らない' do
      without_sortkey = create(:work)
      without_sortkey.update_columns(sortkey: nil) # rubocop:disable Rails/SkipsModelValidations

      expect(Work.with_title_firstchar('その他')).not_to include(without_sortkey)
      expect(Work.with_title_firstchar('は')).not_to include(without_sortkey)
    end

    it 'ページのない文字は、その文字で始まる読み。正規表現としては扱わない' do
      expect(Work.with_title_firstchar('1')).to contain_exactly(not_kana)
      expect(Work.with_title_firstchar('.')).to be_empty
    end

    it 'どの作品も、かなのページか「その他」のどれか 1 つにだけ載る' do
      pages = Kana::KANA_VARIANTS.keys.map { |char| Work.with_title_firstchar(char).pluck(:id) } +
              [Work.with_title_firstchar('その他').pluck(:id)]

      expect(pages.flatten).to match_array(Work.pluck(:id))
    end
  end

  describe '.in_reading_order' do
    let(:series) { { title: 'シリーズ', title_kana: 'しりいず', sortkey: 'しりいす' } }

    it '現行サイトと同じ読みの順 (sortkey、作品名読み、副題読み) に並べる' do
      second = create(:work, **series, subtitle: '02 二話', subtitle_kana: '02 にわ')
      first = create(:work, **series, subtitle: '01 一話', subtitle_kana: '01 いちわ')
      other_reading = create(:work, title: 'しりいす', title_kana: 'しりいす', sortkey: 'しりいす',
                                    subtitle: '99 別', subtitle_kana: '99 べつ')

      works = Work.where(id: [second, first, other_reading]).in_reading_order
      expect(works).to eq([other_reading, first, second])
    end

    it '副題読みのない作品 (NULL でも空文字列でも) を、ある作品より先に並べる' do
      with_subtitle = create(:work, **series, subtitle: '01 一話', subtitle_kana: '01 いちわ')
      null_subtitle = create(:work, **series, subtitle: nil, subtitle_kana: nil)
      empty_subtitle = create(:work, **series, subtitle: '', subtitle_kana: '')

      works = Work.where(id: [with_subtitle, null_subtitle, empty_subtitle]).in_reading_order
      expect(works).to eq([null_subtitle, empty_subtitle, with_subtitle])
    end

    it 'DB のロケールによらず、文字コードの順に並べる (記号、ひらがな、カタカナの順)' do
      katakana = create(:work, sortkey: 'アメリカ')
      hiragana = create(:work, sortkey: 'はなし')
      quoted = create(:work, sortkey: '「あ」')
      first_kana = create(:work, sortkey: 'あさ')

      works = Work.where(id: [katakana, hiragana, quoted, first_kana]).in_reading_order
      expect(works).to eq([quoted, first_kana, hiragana, katakana])
    end

    it '読みがすべて同じ作品は id の順に並べる' do
      later = create(:work, **series, subtitle: nil, subtitle_kana: nil)
      earlier = create(:work, **series, subtitle: nil, subtitle_kana: nil)

      expect(Work.where(id: [earlier, later]).in_reading_order).to eq([later, earlier].sort_by(&:id))
    end
  end
end
