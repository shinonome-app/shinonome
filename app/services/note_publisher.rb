# frozen_string_literal: true

# 底本と関連サイトの備考を、非公開の memo から、公開する note へ移す
#
# これまで備考は非公開 (original_book_secrets.memo, site_secrets.memo) にしかなかった。
# 現行サイトはこれを図書カードと作家ページに出しているので、公開してよいものを note に移す。
#
# 移すもの:
#   底本:       公開中の作品 (Work.published) の底本の memo
#   関連サイト: 公開中の作品か、人物に関連づけられたサイトの memo
# 移さないもの:
#   公開中でない作品の底本 (memo に残す。公開するときに、管理画面で note に書く)
#   空白だけの memo
#   すでに note のあるもの (上書きしない)
#   keep に挙げた ID (内部向けのメモ。memo に残す)
#
# 移すと、memo は空にする。もう一度実行しても、同じ結果になる。
class NotePublisher
  # status:
  #   :published    移した (dry_run では、移す予定)
  #   :kept         keep に挙げてある。何もしない
  #   :unpublished  公開中の作品の底本でない (サイト: 公開中の作品にも人物にも関連づけられていない)。何もしない
  #   :has_note     すでに note がある。何もしない
  Result = Struct.new(:record, :status, :memo, keyword_init: true)

  STATUSES = %i[published kept unpublished has_note].freeze

  attr_reader :dry_run

  # keep_original_book_ids, keep_site_ids: memo に残す底本とサイトの ID
  def initialize(dry_run: true, keep_original_book_ids: [], keep_site_ids: [], today: Time.zone.today)
    @dry_run = dry_run
    @keep_original_book_ids = keep_original_book_ids.to_set
    @keep_site_ids = keep_site_ids.to_set
    @today = today
  end

  def publish_all
    publish_original_books + publish_sites
  end

  # memo のある底本を調べ、必要なら移す。Result の配列を返す
  def publish_original_books
    published_work_ids = Work.published(@today).pluck(:id).to_set
    with_memo(Shinonome::OriginalBookSecret.includes(:original_book).order(:original_book_id)).map do |secret|
      original_book = secret.original_book
      shown = published_work_ids.include?(original_book.work_id)
      publish(original_book, secret, shown:, keep: @keep_original_book_ids.include?(original_book.id))
    end
  end

  # memo のあるサイトを調べ、必要なら移す。Result の配列を返す
  def publish_sites
    shown_site_ids = (WorkSite.where(work_id: Work.published(@today).select(:id)).pluck(:site_id) +
                      PersonSite.pluck(:site_id)).to_set
    with_memo(Shinonome::SiteSecret.includes(:site).order(:site_id)).map do |secret|
      site = secret.site
      publish(site, secret, shown: shown_site_ids.include?(site.id), keep: @keep_site_ids.include?(site.id))
    end
  end

  private

  # 空白だけの memo は対象にしない (全角の空白も空白とみる)
  def with_memo(secrets)
    secrets.reject { |secret| blank_text?(secret.memo) }
  end

  def blank_text?(text)
    text.to_s.match?(/\A[[:space:]]*\z/)
  end

  def publish(record, secret, shown:, keep:)
    memo = secret.memo
    return Result.new(record:, status: :kept, memo:) if keep
    return Result.new(record:, status: :unpublished, memo:) unless shown
    return Result.new(record:, status: :has_note, memo:) unless blank_text?(record.note)

    unless dry_run
      ApplicationRecord.transaction do
        record.update!(note: memo)
        secret.update!(memo: '')
      end
    end
    Result.new(record:, status: :published, memo:)
  end
end
