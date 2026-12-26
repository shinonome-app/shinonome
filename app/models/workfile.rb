# frozen_string_literal: true

# == Schema Information
#
# Table name: workfiles
#
#  id               :bigint           not null, primary key
#  filename         :text
#  filesize         :integer
#  last_updated_on  :date
#  registered_on    :date
#  revision_count   :integer          default(0), not null
#  url              :text
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  charset_id       :bigint           not null
#  compresstype_id  :bigint           not null
#  file_encoding_id :bigint           not null
#  filetype_id      :bigint           not null
#  work_id          :bigint           not null
#
# Indexes
#
#  index_workfiles_on_charset_id        (charset_id)
#  index_workfiles_on_compresstype_id   (compresstype_id)
#  index_workfiles_on_file_encoding_id  (file_encoding_id)
#  index_workfiles_on_filetype_id       (filetype_id)
#  index_workfiles_on_work_id           (work_id)
#
# Foreign Keys
#
#  fk_rails_...  (charset_id => charsets.id)
#  fk_rails_...  (compresstype_id => compresstypes.id)
#  fk_rails_...  (file_encoding_id => file_encodings.id)
#  fk_rails_...  (filetype_id => filetypes.id)
#  fk_rails_...  (work_id => works.id)
#

# 作品ファイル
class Workfile < ApplicationRecord
  belongs_to :work
  belongs_to :filetype
  belongs_to :compresstype
  belongs_to :user, class_name: 'Shinonome::User', optional: true
  belongs_to :file_encoding
  belongs_to :charset

  # Phase 3: ActiveStorageサポート（移行用rake taskでのみ使用）
  has_one_attached :workdata if defined?(ActiveStorage)

  has_one :workfile_secret,
          class_name: 'Shinonome::WorkfileSecret',
          required: true,
          dependent: :destroy

  def filesystem
    @filesystem ||= Workfile::Filesystem.new(self)
  end

  def file_exists?
    filesystem.exists?
  end

  def download_admin_url
    return nil unless persisted? && work

    Rails.application.routes.url_helpers.admin_work_workfile_download_path(work, self)
  end

  accepts_nested_attributes_for :workfile_secret, update_only: true

  after_save :set_filename

  validates :filetype_id, presence: true # rubocop:disable Rails/RedundantPresenceValidationOnBelongsTo
  validates :filetype_id, numericality: { only_integer: true }, if: -> { filetype_id.present? }
  validates :charset_id, presence: true # rubocop:disable Rails/RedundantPresenceValidationOnBelongsTo
  validates :charset_id, numericality: { only_integer: true }, if: -> { charset_id.present? }
  validates :compresstype_id, presence: true # rubocop:disable Rails/RedundantPresenceValidationOnBelongsTo
  validates :compresstype_id, numericality: { only_integer: true }, if: -> { compresstype_id.present? }
  validates :file_encoding_id, presence: true # rubocop:disable Rails/RedundantPresenceValidationOnBelongsTo
  validates :file_encoding_id, numericality: { only_integer: true }, if: -> { file_encoding_id.present? }
  validates :revision_count, numericality: { only_integer: true }

  normalizes :url, with: ->(url) { url.strip }
  validates :url, format: { with: HTTP_URL_FORMAT }, allow_blank: true
  # ファイル名に使用可能な文字：英数字、ハイフン、アンダースコア、ドットのみ。
  # `.` や `..` にならないよう先頭は英数字に限る（DB の CHECK 制約 workfiles_filename_format と同じ条件）
  FILENAME_FORMAT = /\A[a-zA-Z0-9][a-zA-Z0-9\-_.]*\z/
  validates :filename, format: { with: FILENAME_FORMAT }, allow_blank: true

  def self.parse(url, validate: true)
    # ex.
    #   https://www.aozora.gr.jp/cards/001234/files/46340_24939.html
    #   https://www.aozora.gr.jp/cards/001234/files/46340_ruby_24806.zip
    #
    path = URI.parse(url).path
    case path
    #                person_id         extension          ext
    #                            work_id           workfile_id
    when %r{\A/cards/(\d+)/files/(\d+)_([0-9a-z]+)_(\d+)\.([a-z]+)\z}
      person_id = ::Regexp.last_match(1).to_i
      work_id = ::Regexp.last_match(2).to_i
      extension = ::Regexp.last_match(3)
      workfile_id = ::Regexp.last_match(4).to_i
      ext = ::Regexp.last_match(5)

      workfile = Workfile.find(workfile_id)
      return workfile unless validate

      raise ActiveRecord::RecordNotFound, "work_id should be `#{workfile.work.id}`, but is `#{work_id}`" if workfile.work.id != work_id
      raise ActiveRecord::RecordNotFound, "person_id should be `#{workfile.work.card_person_id}`, but is `#{person_id}`" if workfile.work.card_person_id.to_i != person_id
      raise ActiveRecord::RecordNotFound, "ext should be `#{workfile.calc_ext}`, but is `#{ext}`" if workfile.calc_ext != ext
      raise ActiveRecord::RecordNotFound, "extension should be `#{workfile.calc_extension}`, but is `#{extension}`" if workfile.calc_extension != extension
    #                person_id         extension
    #                            work_id      ext
    when %r{\A/cards/(\d+)/files/(\d+)_(\d+)\.([a-z]+)\z}
      person_id = ::Regexp.last_match(1).to_i
      work_id = ::Regexp.last_match(2).to_i
      workfile_id = ::Regexp.last_match(3).to_i
      ext = ::Regexp.last_match(4)
      extension = nil
      workfile = Workfile.find(workfile_id)
      return workfile unless validate

      raise ActiveRecord::RecordNotFound, "work_id should be `#{workfile.work.id}`, but is `#{work_id}`" if workfile.work.id != work_id
      raise ActiveRecord::RecordNotFound, "person_id should be `#{workfile.work.card_person_id}`, but is `#{person_id}`" if workfile.work.card_person_id.to_i != person_id
      raise ActiveRecord::RecordNotFound, "ext should be `#{workfile.calc_ext}`, but is `#{ext}`" if workfile.calc_ext != ext
      raise ActiveRecord::RecordNotFound, "extension should be `#{workfile.calc_extension}`, but is `#{extension}`" if workfile.calc_extension != extension
    else
      raise ArgumentError, "invalid format: `#{path}`"
    end

    workfile
  end

  def html?
    filetype&.html?
  end

  # 「いますぐ…版で読む」に書く種別。現行サイトと同じ: 種別名が X で始まれば XHTML、それ以外は HTML。
  def html_label
    filetype&.name.to_s.start_with?('X') ? 'XHTML' : 'HTML'
  end

  def text?
    filetype&.text?
  end

  def zip?
    compresstype&.zip?
  end

  # 公開サイトでのファイル名。昔に登録されたファイルは filename が空で、現行サイト (www.aozora.gr.jp) は、
  # 作品 ID と、ファイル種別・圧縮形式の拡張子から名前を決める:
  #   ルビありテキスト (rtxt): <作品>_ruby.<圧縮>、圧縮なしなら <作品>_ruby.txt
  #   それ以外:               <作品>_<種別>.<圧縮>、圧縮なしなら <作品>.<種別>
  # komadome-rs (generator/site_paths.rs の workfile_name) と同じ規則。変えるときは両方を変える。
  def filename_to_download
    return filename if filename.present?

    file_ext = filetype&.extension.presence
    return nil if file_ext.nil?

    archive_ext = compresstype&.extension.presence
    archive_ext = nil if archive_ext == 'none'

    if file_ext == 'rtxt'
      "#{work_id}_ruby.#{archive_ext || 'txt'}"
    elsif archive_ext
      "#{work_id}_#{file_ext}.#{archive_ext}"
    else
      "#{work_id}.#{file_ext}"
    end
  end

  def using_ruby?
    file_content = content
    return false if file_content.nil?

    file_content.force_encoding('Shift_JIS')
    utf8_content = file_content.encode('UTF-8')
    utf8_content.match?(/《.*》/)
  end

  def compressed?
    compresstype&.compressed?
  end

  # ファイル内容の取得（Filesystemのみ）
  def content
    filesystem.exists? ? filesystem.read : nil
  end

  # ファイルサイズの取得
  def file_size
    filesystem.exists? ? filesystem.size : (filesize || 0)
  end

  # ActiveStorageファイルの削除（移行用rakeタスクでのみ使用）
  def purge_activestorage_file
    return unless defined?(ActiveStorage) && respond_to?(:workdata)

    workdata.purge if workdata.attached?
  end

  def uncompressed_workdata
    return nil if compresstype.blank?

    content = filesystem.read
    return content unless compressed?

    raise 'サポートしていない圧縮形式です' if compresstype.lha? || compresstype.sit?

    if compresstype.zip?
      unzip_filesystem_data
    elsif compresstype.gzip?
      gunzip_filesystem_data
    else
      raise 'サポートしていない圧縮形式です'
    end
  end

  def unzip_filesystem_data
    return nil unless filesystem.exists?

    Zip::File.open(filesystem.path) do |zip|
      zip.each do |entry|
        return entry.get_input_stream.read if entry.name =~ /\.txt\z/
      end
    end
  end

  def gunzip_filesystem_data
    return nil unless filesystem.exists?

    File.open(filesystem.path, 'rb') do |file|
      Zlib::GzipReader.open(file) do |gz|
        return gz.read
      end
    end
  end

  def generate_filename
    # URLがある場合はfilenameは空、filesizeは0
    return if url.present?

    ext = calc_ext
    extension = calc_extension

    if extension
      "#{work.id}_#{extension}_#{id}.#{ext}"
    else
      "#{work.id}_#{id}.#{ext}"
    end
  end

  def calc_extension
    if filetype&.rtxt?
      'ruby'
    elsif compresstype&.compressed?
      filetype&.extension
    end
  end

  def calc_ext
    if compresstype&.compressed?
      compresstype.extension
    elsif filetype&.rtxt?
      'txt'
    else
      filetype&.extension
    end
  end

  def download_url
    url.presence || (Rails.application.config.x.main_site_url + download_path)
  end

  # 公開サイトでのファイルのパス。名前の登録されていないファイルは、現行サイトと同じ名前を補う (filename_to_download)。
  def download_path
    "/cards/#{work.card_person_id}/files/#{filename_to_download}"
  end

  private

  def set_filename
    update_columns(filename: generate_filename) if filename.blank? # rubocop:disable Rails/SkipsModelValidations
  end
end
