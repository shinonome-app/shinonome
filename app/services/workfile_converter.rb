# frozen_string_literal: true

# Workfileのファイルのファイルタイプを変換する
#
# 主にテキストでアップロードされたファイルをzipやHTMLに変換するために使う想定
class WorkfileConverter
  def convert_format(workfile)
    filename = workfile.filename
    return Result.new(converted: false, workfile:) if File.extname(filename) != '.txt'

    # Phase 3: Filesystemのみ使用
    if workfile.filesystem.exists?
      convert_format_filesystem(workfile)
    else
      Result.new(converted: false, workfile:)
    end
  end

  private

  # Filesystem版
  def convert_format_filesystem(workfile)
    if workfile.html?
      convert_to_html(workfile)
    elsif workfile.zip?
      convert_to_zip(workfile)
    else
      Result.new(converted: false, workfile:)
    end
  end

  # HTML変換
  def convert_to_html(workfile)
    new_filename = workfile.filename.gsub(/\.txt$/, '.html')

    Dir.mktmpdir do |dir|
      src_file = File.join(dir, 'source.txt')
      dest_file = File.join(dir, 'output.html')

      begin
        # ソースファイルをコピー（Shift_JISエンコーディングを保持）
        FileUtils.cp(workfile.filesystem.path, src_file)

        # 空ファイルチェック
        return Result.new(converted: false, workfile:) if File.empty?(src_file)

        # aozora2html gemを使用してHTML変換
        # gemはコマンドライン形式で使用する必要がある
        # エラー出力は/dev/nullにリダイレクト
        success = system('bundle', 'exec', 'aozora2html', src_file, dest_file, err: :out, out: File::NULL)

        return Result.new(converted: false, workfile:) unless success && File.exist?(dest_file)

        replace_source(workfile, new_filename, dest_file)
      rescue StandardError => _e
        return Result.new(converted: false, workfile:)
      end
    end

    Result.new(converted: true, workfile:)
  rescue StandardError => _e
    Result.new(converted: false, workfile:)
  end

  # ZIP変換
  def convert_to_zip(workfile)
    new_filename = workfile.filename.gsub(/\.txt$/, '.zip')

    Dir.mktmpdir do |dir|
      src_file = File.join(dir, 'source.txt')
      dest_file = File.join(dir, 'output.zip')

      begin
        # ソースファイルから内容を読み込み
        content = File.read(workfile.filesystem.path)
        File.binwrite(src_file, content)

        Zip::File.open(dest_file, create: true) do |zipfile|
          zipfile.add(workfile.filename, src_file)
        end
      rescue StandardError => _e
        return Result.new(converted: false, workfile:)
      end

      replace_source(workfile, new_filename, dest_file)
    end

    Result.new(converted: true, workfile:)
  rescue StandardError => _e
    Result.new(converted: false, workfile:)
  end

  # 元のテキストを、変換したファイルに置き換える。
  # ファイル名とサイズを変換後のものにし、元のテキストは保存先に残さない
  def replace_source(workfile, new_filename, converted_file)
    source_path = workfile.filesystem.path

    workfile.filename = new_filename
    FileUtils.cp(converted_file, workfile.filesystem.path)
    workfile.filesize = File.size(workfile.filesystem.path)
    workfile.save!

    FileUtils.rm_f(source_path)
  end

  # 結果返却用
  class Result
    attr_reader :workfile

    def initialize(converted:, workfile:)
      @converted = converted
      @workfile = workfile
    end

    def converted?
      @converted
    end
  end
end
