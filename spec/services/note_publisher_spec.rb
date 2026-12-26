# frozen_string_literal: true

require 'rails_helper'

RSpec.describe NotePublisher do
  let(:published_work) { create(:work, work_status_id: 1, started_on: Date.new(2020, 1, 1)) }
  let(:unpublished_work) { create(:work, work_status_id: 3, started_on: Date.new(2020, 1, 1)) }
  let(:options) { {} }
  let(:publisher) { NotePublisher.new(dry_run: false, **options) }

  def original_book_with_memo(work, memo, note: nil)
    create(:original_book, work:, note:).tap { |book| book.original_book_secret.update!(memo:) }
  end

  def site_with_memo(memo)
    create(:site).tap { |site| create(:site_secret, site:, memo:) }
  end

  describe '#publish_original_books' do
    it '公開中の作品の底本の memo を note に移し、memo を空にする' do
      book = original_book_with_memo(published_work, "1989（平成元）年11月15日34刷改版\n")

      results = publisher.publish_original_books

      expect(results.map(&:status)).to eq([:published])
      expect(book.reload.note).to eq("1989（平成元）年11月15日34刷改版\n")
      expect(book.shown_note).to eq('1989（平成元）年11月15日34刷改版')
      expect(book.original_book_secret.reload.memo).to eq('')
    end

    it '公開中でない作品の底本は、memo に残す' do
      book = original_book_with_memo(unpublished_work, '入力中のメモ')

      expect(publisher.publish_original_books.map(&:status)).to eq([:unpublished])
      expect(book.reload.note).to be_nil
      expect(book.original_book_secret.reload.memo).to eq('入力中のメモ')
    end

    it '公開日が先の作品の底本は、memo に残す' do
      work = create(:work, work_status_id: 1, started_on: Date.new(2099, 1, 1))
      original_book_with_memo(work, 'まだ公開していない')

      expect(publisher.publish_original_books.map(&:status)).to eq([:unpublished])
    end

    it '空白だけの memo (全角の空白を含む) は、対象にしない' do
      book = original_book_with_memo(published_work, "　\n ")

      expect(publisher.publish_original_books).to eq([])
      expect(book.reload.note).to be_nil
      expect(book.original_book_secret.reload.memo).to eq("　\n ")
    end

    context 'keep に挙げた底本' do
      let(:book) { original_book_with_memo(published_work, '出版社は中央公論社か？（小林）') }
      let(:options) { { keep_original_book_ids: [book.id] } }

      it 'memo に残す' do
        expect(publisher.publish_original_books.map(&:status)).to eq([:kept])
        expect(book.reload.note).to be_nil
        expect(book.original_book_secret.reload.memo).to eq('出版社は中央公論社か？（小林）')
      end
    end

    it 'すでに note のある底本は、上書きしない' do
      book = original_book_with_memo(published_work, '前の備考', note: '書き直した備考')

      expect(publisher.publish_original_books.map(&:status)).to eq([:has_note])
      expect(book.reload.note).to eq('書き直した備考')
      expect(book.original_book_secret.reload.memo).to eq('前の備考')
    end

    it 'もう一度実行しても、同じ結果になる' do
      book = original_book_with_memo(published_work, '底本は親本の覆刻版です。')
      publisher.publish_original_books

      expect(publisher.publish_original_books).to eq([])
      expect(book.reload.note).to eq('底本は親本の覆刻版です。')
    end

    context 'dry_run のとき' do
      let(:publisher) { NotePublisher.new }

      it '何を移すかを返すだけで、移さない' do
        book = original_book_with_memo(published_work, '底本は親本の覆刻版です。')

        results = publisher.publish_original_books

        expect(results.map(&:status)).to eq([:published])
        expect(results.first.record).to eq(book)
        expect(book.reload.note).to be_nil
        expect(book.original_book_secret.reload.memo).to eq('底本は親本の覆刻版です。')
      end
    end
  end

  describe '#publish_sites' do
    it '公開中の作品に関連づけられたサイトの memo を note に移す' do
      site = site_with_memo('未公開の作品を参照できます。')
      create(:work_site, work: published_work, site:)

      expect(publisher.publish_sites.map(&:status)).to eq([:published])
      expect(site.reload.note).to eq('未公開の作品を参照できます。')
      expect(site.site_secret.reload.memo).to eq('')
    end

    it '人物に関連づけられたサイトの memo を note に移す' do
      site = site_with_memo('作家の記念館')
      create(:person_site, site:)

      expect(publisher.publish_sites.map(&:status)).to eq([:published])
      expect(site.reload.note).to eq('作家の記念館')
    end

    it '公開中でない作品にだけ関連づけられたサイトは、memo に残す' do
      site = site_with_memo('入力中の作品のサイト')
      create(:work_site, work: unpublished_work, site:)

      expect(publisher.publish_sites.map(&:status)).to eq([:unpublished])
      expect(site.reload.note).to be_nil
    end

    context 'keep に挙げたサイト' do
      let(:site) { site_with_memo('旧 URL から移転') }
      let(:options) { { keep_site_ids: [site.id] } }

      it 'memo に残す' do
        create(:person_site, site:)

        expect(publisher.publish_sites.map(&:status)).to eq([:kept])
        expect(site.reload.note).to be_nil
        expect(site.site_secret.reload.memo).to eq('旧 URL から移転')
      end
    end
  end

  describe '#publish_all' do
    it '底本とサイトの両方を調べる' do
      original_book_with_memo(published_work, '底本の備考')
      site = site_with_memo('サイトの備考')
      create(:person_site, site:)

      expect(publisher.publish_all.map { |r| r.record.class }).to eq([OriginalBook, Site])
    end
  end
end
