# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WorkfileCreator do
  let(:person) { create(:person) }
  let(:work) { create(:work) }
  let(:filetype) { Filetype.find(2) }
  let(:charset) { Charset.find(1) }
  let(:compresstype) { Compresstype.find(1) }
  let(:file_encoding) { FileEncoding.find(1) }
  let(:uploaded_file) do
    file = StringIO.new('test content')
    file.define_singleton_method(:original_filename) { 'test.zip' }
    file
  end

  let(:valid_params) do
    {
      work_id: work.id,
      filetype_id: filetype.id,
      compresstype_id: compresstype.id,
      file_encoding_id: file_encoding.id,
      charset_id: charset.id,
      workfile_secret_attributes: { memo: 'test memo' }
    }
  end

  before do
    # Ensure work has a person for card_person_id
    role = Role.first || create(:role)
    work.work_people.create!(person: person, role: role)
  end

  describe '#create' do
    let(:service) { WorkfileCreator.new }

    context 'with valid parameters and file' do
      it 'creates workfile with canonicalized filename successfully' do
        result = service.create(valid_params, uploaded_file)

        expect(result).to be_success
        expect(result.workfile).to be_persisted
        expect(result.workfile.filename).to eq("#{work.id}_#{result.workfile.id}.txt")
        expect(result.message).to eq('ワークファイルが正常に作成されました。')
      end

      it 'saves file to filesystem' do
        result = service.create(valid_params, uploaded_file)

        expect(result.workfile.filesystem.exists?).to be true
        expect(result.workfile.filesystem.read).to eq('test content')
      end

      it '修正回数を指定しなければ 0 になる' do
        result = service.create(valid_params, uploaded_file)

        expect(result.workfile.reload.revision_count).to eq(0)
      end
    end

    context 'ファイル名の自動採番（旧DBと同じ規則）' do
      it 'ルビ付きテキストは「作品番号_ruby_連番.txt」になる' do
        params = valid_params.merge(filetype_id: 1, compresstype_id: 1) # rtxt, 圧縮なし
        result = service.create(params, uploaded_file)

        expect(result).to be_success
        expect(result.workfile.filename).to eq("#{work.id}_ruby_#{result.workfile.id}.txt")
        result.workfile.filesystem.delete
      end

      it '圧縮ありは種別から拡張子を決めて「作品番号_種別_連番.zip」になる' do
        params = valid_params.merge(filetype_id: 3, compresstype_id: 2) # HTML, ZIP圧縮
        result = service.create(params, uploaded_file)

        expect(result).to be_success
        expect(result.workfile.filename).to eq("#{work.id}_html_#{result.workfile.id}.zip")
        result.workfile.filesystem.delete
      end
    end

    context 'when no file is provided' do
      it 'returns failure result' do
        result = service.create(valid_params, nil)

        expect(result).to be_failure
        expect(result.no_file_error?).to be true
        expect(result.message).to eq('ファイルが選択されていません')
      end
    end

    context 'with a file larger than the limit' do
      before { stub_const('Workfile::MAX_FILE_SIZE', uploaded_file.size - 1) }

      it 'returns failure result without saving the workfile or the file' do
        result = nil
        expect { result = service.create(valid_params, uploaded_file) }.not_to change(Workfile, :count)

        expect(result).to be_failure
        expect(result.validation_error?).to be true
        expect(result.workfile.errors[:workdata]).to include(a_string_matching(/大きすぎます/))
      end

      it 'accepts a file of exactly the limit' do
        stub_const('Workfile::MAX_FILE_SIZE', uploaded_file.size)

        result = service.create(valid_params, uploaded_file)

        expect(result).to be_success
        result.workfile.filesystem.delete
      end
    end

    context 'with invalid parameters' do
      let(:invalid_params) { valid_params.merge(filetype_id: nil) }

      it 'returns failure result with validation error' do
        result = service.create(invalid_params, uploaded_file)

        expect(result).to be_failure
        expect(result.validation_error?).to be true
        expect(result.message).to eq('バリデーションエラー')
        expect(result.workfile).not_to be_persisted
      end
    end

    context 'when filesystem save fails' do
      it 'returns failure result and cleans up' do
        # Create a mock filesystem that will fail on save
        filesystem_mock = instance_double(Workfile::Filesystem)
        allow(filesystem_mock).to receive(:save).and_raise(StandardError, 'Disk full')
        allow(filesystem_mock).to receive(:exists?).and_return(false)
        allow(filesystem_mock).to receive(:delete)

        # Mock the filesystem method to return our mock
        allow_any_instance_of(Workfile).to receive(:filesystem).and_return(filesystem_mock)

        result = service.create(valid_params, uploaded_file)

        expect(result).to be_failure
        expect(result.message).to include('ファイル保存に失敗しました: Disk full')
        expect(Workfile.count).to eq(0) # Should be cleaned up
      end
    end
  end

  describe 'テキストの変換' do
    let(:service) { WorkfileCreator.new }
    let(:text_file) do
      file = StringIO.new(File.binread('spec/fixtures/text/01jo.txt'))
      file.define_singleton_method(:original_filename) { '01jo.txt' }
      file
    end

    def files_of(workfile)
      Dir.children(File.dirname(workfile.filesystem.path))
    end

    after do
      Workfile.find_each { |w| FileUtils.rm_rf(File.dirname(w.filesystem.path)) }
    end

    it 'テキストを HTML の種別で登録すると、変換した HTML だけが残り、サイズはその HTML のもの' do
      result = service.create(valid_params.merge(filetype_id: 9), text_file)

      expect(result).to be_success
      workfile = result.workfile.reload
      expect(workfile.filename).to eq("#{work.id}_#{workfile.id}.html")
      expect(files_of(workfile)).to eq([workfile.filename])
      expect(workfile.filesize).to eq(File.size(workfile.filesystem.path))
    end

    it 'テキストを ZIP 圧縮で登録すると、変換した ZIP だけが残り、サイズはその ZIP のもの' do
      result = service.create(valid_params.merge(filetype_id: 1, compresstype_id: 2), text_file)

      expect(result).to be_success
      workfile = result.workfile.reload
      expect(workfile.filename).to eq("#{work.id}_ruby_#{workfile.id}.zip")
      expect(files_of(workfile)).to eq([workfile.filename])
      expect(workfile.filesize).to eq(File.size(workfile.filesystem.path))
    end

    it '登録済みのファイルをテキストで差し替えても、変換したファイルだけが残る' do
      workfile = service.create(valid_params.merge(filetype_id: 9), text_file).workfile
      text_file.rewind

      result = service.update(workfile, {}, text_file)

      expect(result).to be_success
      expect(files_of(workfile.reload)).to eq([workfile.filename])
      expect(workfile.filesize).to eq(File.size(workfile.filesystem.path))
    end
  end

  describe '#update' do
    let(:service) { WorkfileCreator.new }
    let!(:workfile) { create(:workfile, valid_params.merge(filename: 'original.zip')) }

    context 'with file update' do
      let(:new_uploaded_file) do
        file = StringIO.new('updated content')
        file.define_singleton_method(:original_filename) { 'updated.zip' }
        file
      end

      before do
        # Create original file
        workfile.filesystem.save(uploaded_file)
      end

      after do
        workfile.filesystem.delete if workfile.filesystem.exists?
      end

      it 'rejects a file larger than the limit and keeps the current file' do
        stub_const('Workfile::MAX_FILE_SIZE', new_uploaded_file.size - 1)

        result = service.update(workfile, { charset_id: charset.id }, new_uploaded_file)

        expect(result).to be_failure
        expect(result.workfile.errors[:workdata]).to include(a_string_matching(/大きすぎます/))
        expect(workfile.reload.filename).to eq('original.zip')
        expect(workfile.filesystem.read).to eq('test content')
      end

      it 'updates workfile and file successfully' do
        result = service.update(workfile, { charset_id: charset.id }, new_uploaded_file)

        expect(result).to be_success
        expect(result.workfile.filename).to eq("#{work.id}_#{workfile.id}.txt")
        expect(result.workfile.filesystem.read).to eq('updated content')
        expect(result.message).to eq('ワークファイルが正常に更新されました。')
      end

      it 'ファイルを差し替えると、修正回数が 1 増える' do
        expect { service.update(workfile, { charset_id: charset.id }, new_uploaded_file) }
          .to change { workfile.reload.revision_count }.from(1).to(2)
      end

      it '画面の修正回数が元の値のままなら、差し替えで 1 増える' do
        result = service.update(workfile, { revision_count: '1' }, new_uploaded_file)

        expect(result).to be_success
        expect(workfile.reload.revision_count).to eq(2)
      end

      it '画面で修正回数を書き換えていたら、入力された値をそのまま使う' do
        result = service.update(workfile, { revision_count: '5' }, new_uploaded_file)

        expect(result).to be_success
        expect(workfile.reload.revision_count).to eq(5)
      end

      it '旧システムから引き継いだ負の修正回数でも、差し替えて 1 増やせる' do
        workfile.update_column(:revision_count, -1) # rubocop:disable Rails/SkipsModelValidations

        result = service.update(workfile, { charset_id: charset.id }, new_uploaded_file)

        expect(result).to be_success
        expect(workfile.reload.revision_count).to eq(0)
      end

      it '差し替えに失敗したら、修正回数は増えない' do
        allow(workfile).to receive(:save).and_raise(StandardError, 'boom')

        result = service.update(workfile, { charset_id: charset.id }, new_uploaded_file)

        expect(result).to be_failure
        expect(Workfile.find(workfile.id).revision_count).to eq(1)
      end

      it '検証で弾かれるファイル名なら、ディスクに何も書かずに失敗する' do
        original_path = workfile.filesystem.path
        bad_file = StringIO.new('bad content')
        bad_file.define_singleton_method(:original_filename) { 'a b;c.zip' }

        result = service.update(workfile, {}, bad_file)

        expect(result).to be_failure
        expect(result.validation_error?).to be true
        expect(File.exist?(File.join(File.dirname(original_path), 'a b;c.zip'))).to be false
        expect(File.read(original_path)).to eq('test content')
        expect(Dir.glob("#{original_path}*")).to eq([original_path.to_s])
      end

      it '書き込みのあとで失敗したら、更新前のパスに元のファイルを戻し、DB のファイル名も戻す' do
        original_path = workfile.filesystem.path
        allow(workfile).to receive(:save).and_raise(StandardError, 'boom')

        result = service.update(workfile, { charset_id: charset.id }, new_uploaded_file)

        expect(result).to be_failure
        expect(File.read(original_path)).to eq('test content')
        expect(Dir.glob(File.join(File.dirname(original_path), '*'))).to eq([original_path.to_s])
        expect(Workfile.find(workfile.id).filename).to eq('original.zip')
      end
    end

    context 'with metadata update only' do
      it 'updates metadata successfully' do
        result = service.update(workfile, { workfile_secret_attributes: { id: workfile.workfile_secret.id, memo: 'updated memo' } }, nil)

        expect(result).to be_success
        expect(result.workfile.workfile_secret.memo).to eq('updated memo')
        expect(result.message).to eq('ワークファイルが正常に更新されました。')
      end

      it 'ファイルを差し替えなければ、修正回数は変わらない' do
        expect { service.update(workfile, { charset_id: charset.id }, nil) }
          .not_to(change { workfile.reload.revision_count })
      end
    end

    context 'with invalid metadata' do
      it 'returns failure result' do
        result = service.update(workfile, { filetype_id: nil }, nil)

        expect(result).to be_failure
        expect(result.validation_error?).to be true
      end
    end
  end

  describe '#destroy' do
    let(:service) { WorkfileCreator.new }
    let!(:workfile) { create(:workfile, valid_params.merge(filename: 'to_delete.zip')) }

    before do
      workfile.filesystem.save(uploaded_file)
    end

    it 'destroys workfile and deletes file successfully' do
      expect(workfile.filesystem.exists?).to be true

      result = service.destroy(workfile)

      expect(result).to be_success
      expect(result.message).to eq('削除しました.')
      expect(Workfile.exists?(workfile.id)).to be false
      expect(workfile.filesystem.exists?).to be false
    end
  end

  describe 'Result class' do
    it 'has correct success state' do
      result = described_class::Result.new(success: true, workfile: nil, message: 'success')

      expect(result.success?).to be true
      expect(result.failure?).to be false
    end

    it 'has correct failure state' do
      result = described_class::Result.new(success: false, workfile: nil, message: 'failure', error_type: :validation_error)

      expect(result.success?).to be false
      expect(result.failure?).to be true
      expect(result.validation_error?).to be true
      expect(result.no_file_error?).to be false
    end
  end
end
