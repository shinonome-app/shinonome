# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WorkfileMover do
  let(:base_dir) { Pathname.new(Dir.mktmpdir('workfile_mover')) }
  let(:work) { create(:work) }
  # 人物 ID の小さいほうが筆頭著者。登録は、ID の大きいほうが先
  let(:first_author) { create(:person) }
  let(:other_author) { create(:person) }
  let(:workfile) { create(:workfile, :zip, work:) }
  let(:mover) { WorkfileMover.new(base_dir:, dry_run: false) }

  before do
    first_author
    create(:work_person, work:, person: other_author, role_id: 1)
    create(:work_person, work:, person: first_author, role_id: 1)
  end

  after { FileUtils.remove_entry(base_dir) }

  def path_under(person, name = workfile.filename)
    base_dir.join(format('%06d', person.id), 'files', name)
  end

  def place_file(path, content = 'zip')
    FileUtils.mkdir_p(path.dirname)
    File.write(path, content)
  end

  def statuses(results = mover.move_all)
    results.map(&:status)
  end

  it '前提: 筆頭著者は、人物 ID の小さいほう' do
    expect(work.first_author).to eq(first_author)
  end

  context 'ファイルが、ほかの著者のディレクトリにあるとき' do
    before { place_file(path_under(other_author)) }

    it '筆頭著者のディレクトリへ移す' do
      results = mover.move_all

      expect(statuses(results)).to eq([:moved])
      expect(results.first).to have_attributes(workfile:, from: path_under(other_author), to: path_under(first_author))
      expect(path_under(first_author).read).to eq('zip')
      expect(path_under(other_author)).not_to exist
    end

    it 'もう一度実行すると、何もしない' do
      mover.move_all

      expect(statuses).to eq([:in_place])
    end

    it 'dry_run では、移さずに、移す予定として返す' do
      results = WorkfileMover.new(base_dir:).move_all

      expect(statuses(results)).to eq([:moved])
      expect(path_under(other_author)).to exist
      expect(path_under(first_author)).not_to exist
    end

    it '作品を指定して移せる' do
      expect(statuses(mover.move_files_of(work))).to eq([:moved])
      expect(path_under(first_author)).to exist
    end
  end

  context 'filename が空の、昔に登録されたファイル' do
    before { workfile.update_columns(filename: nil) } # rubocop:disable Rails/SkipsModelValidations

    it '前提: 置いてある名前は、ファイル ID の入らない、現行サイトの名前' do
      expect(workfile.filename_to_download).to eq("#{work.id}_ruby.zip")
    end

    it '現行サイトの名前で、筆頭著者のディレクトリにあれば、何もしない' do
      place_file(path_under(first_author, workfile.filename_to_download))

      expect(statuses).to eq([:in_place])
    end

    it '現行サイトの名前で、ほかの著者のディレクトリにあれば、筆頭著者のディレクトリへ移す' do
      place_file(path_under(other_author, workfile.filename_to_download))

      expect(statuses).to eq([:moved])
      expect(path_under(first_author, workfile.filename_to_download)).to exist
      expect(path_under(other_author, workfile.filename_to_download)).not_to exist
    end
  end

  it '筆頭著者のディレクトリにあれば、何もしない' do
    place_file(path_under(first_author))

    expect(statuses).to eq([:in_place])
  end

  it 'どの著者のディレクトリにもなければ、missing' do
    workfile

    expect(statuses).to eq([:missing])
  end

  context '筆頭著者のディレクトリと、ほかの著者のディレクトリの両方にあるとき' do
    it '上書きせずに conflict を返す (中身が違う)' do
      place_file(path_under(first_author), 'new')
      place_file(path_under(other_author), 'old')

      results = mover.move_all

      expect(statuses(results)).to eq([:conflict])
      expect(results.first.note).to include('中身が違う')
      expect(path_under(first_author).read).to eq('new')
      expect(path_under(other_author).read).to eq('old')
    end

    it '中身が同じでも、消さずに conflict を返す' do
      place_file(path_under(first_author))
      place_file(path_under(other_author))

      results = mover.move_all

      expect(results.first).to have_attributes(status: :conflict)
      expect(results.first.note).to include('中身は同じ')
      expect(path_under(other_author)).to exist
    end
  end

  it 'ほかの著者のディレクトリの 2 か所以上にあれば、移さずに ambiguous を返す' do
    third_author = create(:person)
    create(:work_person, work:, person: third_author, role_id: 1)
    place_file(path_under(other_author))
    place_file(path_under(third_author))

    expect(statuses).to eq([:ambiguous])
    expect(path_under(first_author)).not_to exist
  end

  it '翻訳者のディレクトリは探さない' do
    translator = create(:person)
    create(:work_person, work:, person: translator, role_id: 2)
    place_file(path_under(translator))

    expect(statuses).to eq([:missing])
    expect(path_under(translator)).to exist
  end

  it 'URL だけのファイルは対象にしない' do
    workfile.update_columns(url: 'https://example.com/a.zip') # rubocop:disable Rails/SkipsModelValidations

    expect(mover.move_all).to eq([])
  end

  it '著者が 1 人の作品は調べない' do
    single = create(:work, :with_person)
    create(:workfile, :zip, work: single)
    workfile

    expect(mover.move_all.map(&:workfile)).to eq([workfile])
  end
end
