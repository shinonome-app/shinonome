# frozen_string_literal: true

require 'rails_helper'

RSpec.describe TypesettingFileCleaner do
  let(:base_dir) { Pathname(Dir.mktmpdir('typesettings')) }
  let(:typesetting) { Typesetting.create!(user: create(:user), original_filename: 'sample.txt') }
  let(:missing_id) { typesetting.id + 1 }

  after { FileUtils.rm_rf(base_dir) }

  def write(relative_path)
    path = base_dir.join(relative_path)
    FileUtils.mkdir_p(path.dirname)
    File.binwrite(path, 'x')
    path
  end

  describe '#orphan_files' do
    it 'レコードのない変換結果と入力のファイルを返す' do
      orphans = [write("20261201/file_#{missing_id}.html"), write("20261201/source_#{missing_id}.txt")]
      write("20261201/file_#{typesetting.id}.html")
      write("20261201/source_#{typesetting.id}.txt")

      expect(TypesettingFileCleaner.new(base_dir:).orphan_files).to match_array(orphans)
    end

    it '名前の形が違うファイルと、日付のディレクトリの直下にないファイルは返さない' do
      write("20261201/memo_#{missing_id}.txt")
      write("20261201/file_#{missing_id}.html.bak")
      write("file_#{missing_id}.html")
      write("20261201/sub/file_#{missing_id}.html")

      expect(TypesettingFileCleaner.new(base_dir:).orphan_files).to be_empty
    end

    it 'ディレクトリがなければ何も返さない' do
      expect(TypesettingFileCleaner.new(base_dir: base_dir.join('none')).orphan_files).to be_empty
    end
  end

  describe '#clean' do
    let!(:orphan) { write("20261201/file_#{missing_id}.html") }
    let!(:kept) { write("20261201/file_#{typesetting.id}.html") }

    it 'dry_run では消さずに、消す予定のファイルを返す' do
      expect(TypesettingFileCleaner.new(base_dir:).clean).to eq([orphan])
      expect(orphan).to exist
    end

    it 'レコードのないファイルだけを消す' do
      expect(TypesettingFileCleaner.new(dry_run: false, base_dir:).clean).to eq([orphan])
      expect(orphan).not_to exist
      expect(kept).to exist
    end
  end
end
