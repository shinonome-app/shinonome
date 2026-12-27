# frozen_string_literal: true

# 組版変換のレコードがないのに残っている、変換結果と入力のファイルを消す
#
# 以前は、組版変換を削除してもレコードしか消えず、ファイル (公開前の原稿) が残っていた。
# いまは Typesetting が削除のときにファイルも消すので、それより前に残ったものを掃除するために使う。
#
# 消すのは、名前が file_<ID>.html か source_<ID>.txt で、その ID のレコードがないファイルだけ。
# それ以外の名前のファイルと、空になった日付のディレクトリには触らない。
class TypesettingFileCleaner
  FILENAME_FORMAT = /\A(?:file_(?<id>\d+)\.html|source_(?<id>\d+)\.txt)\z/

  attr_reader :base_dir, :dry_run

  def initialize(dry_run: true, base_dir: Typesetting.base_dir)
    @dry_run = dry_run
    @base_dir = Pathname(base_dir)
  end

  # レコードのないファイルのパス
  def orphan_files
    files_by_id = typesetting_files.group_by { |_path, id| id }
    existing_ids = Typesetting.where(id: files_by_id.keys).pluck(:id)

    files_by_id.except(*existing_ids).values.flatten(1).map(&:first).sort
  end

  # レコードのないファイルを消し、そのパスを返す (dry_run では、消さずに返すだけ)
  def clean
    orphan_files.each { |path| FileUtils.rm_f(path) unless dry_run }
  end

  private

  # [パス, ID] の組。日付のディレクトリの直下だけを見る
  def typesetting_files
    base_dir.glob('*/*').filter_map do |path|
      matched = FILENAME_FORMAT.match(path.basename.to_s)
      [path, matched[:id].to_i] if matched && path.file?
    end
  end
end
