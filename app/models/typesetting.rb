# frozen_string_literal: true

# == Schema Information
#
# Table name: typesettings
#
#  id                :bigint           not null, primary key
#  comment           :text
#  content           :text
#  original_filename :text
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  user_id           :bigint           not null
#  work_id           :bigint
#
# Indexes
#
#  index_typesettings_on_user_id  (user_id)
#  index_typesettings_on_work_id  (work_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#  fk_rails_...  (work_id => works.id)
#
class Typesetting < ApplicationRecord
  belongs_to :user, class_name: 'Shinonome::User'
  belongs_to :work, optional: true

  validates :original_filename, presence: true

  # 変換するテキストの大きさの上限。変換のときに全体をメモリに読み込むので、青空文庫のテキストとして十分な大きさにとどめる
  MAX_SOURCE_SIZE = 20.megabytes

  after_destroy_commit :remove_files

  def self.base_dir
    Rails.root.join('data/typesettings')
  end

  def file_path
    self.class.base_dir.join(created_date_path, "file_#{id}.html")
  end

  # 正規化済み (Shift_JIS + CR+LF) 入力ファイルの保存先
  def source_path
    self.class.base_dir.join(created_date_path, "source_#{id}.txt")
  end

  def result_filename
    "#{File.basename(original_filename, '.*')}.html"
  end

  def source_filename
    "#{File.basename(original_filename, '.*')}.txt"
  end

  def source_available?
    File.exist?(source_path)
  end

  def created_date_path
    created_at.strftime('%Y%m%d')
  end

  private

  def remove_files
    FileUtils.rm_f([file_path, source_path])
  end
end
