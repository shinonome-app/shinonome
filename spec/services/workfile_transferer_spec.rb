# frozen_string_literal: true

require 'rails_helper'

RSpec.describe WorkfileTransferer do
  let(:transferer) { WorkfileTransferer.new }
  let(:work) { create(:work, work_status_id: 1, started_on: Time.zone.today) }
  let!(:workfile) { create(:workfile, work:) }
  let(:env) do
    { 'RSYNC_PASS_FILE' => 'KEY-LINE1@NL@KEY-LINE2', 'RSYNC_KNOWN_HOSTS' => 'example.com ssh-ed25519 AAAA',
      'RSYNC_SERVER_PATH' => 'rsync@example.com:/srv/cards' }
  end

  around do |example|
    original = env.keys.index_with { |k| ENV.fetch(k, nil) }
    env.each { |k, v| ENV[k] = v }
    example.run
  ensure
    original.each { |k, v| ENV[k] = v }
    FileUtils.rm_f([transferer.rsync_keyfile, Rails.root.join('tmp/rsync_known_hosts')])
  end

  describe '#transfer_files' do
    it 'シェルを通さずに rsync を呼び、ホスト鍵を検証する' do
      allow(transferer).to receive(:system).and_return(true)

      transferer.transfer_files

      src_path = workfile.reload.filesystem.path.to_s
      expect(transferer).to have_received(:system).with(
        'rsync', '-avhz', '--protect-args', '-e',
        a_string_including('StrictHostKeyChecking=yes', "UserKnownHostsFile=#{transferer.known_hosts_file}"),
        src_path,
        "rsync@example.com:/srv/cards/#{src_path.sub(%r{^.*/data/workfiles/}, '')}"
      )
    end

    it '鍵と known_hosts を 0600 で書き出す' do
      allow(transferer).to receive(:system).and_return(true)

      transferer.transfer_files

      expect(File.read(transferer.rsync_keyfile)).to eq("KEY-LINE1\nKEY-LINE2")
      expect(File.read(transferer.known_hosts_file)).to eq('example.com ssh-ed25519 AAAA')
      expect(File.stat(transferer.rsync_keyfile).mode & 0o777).to eq(0o600)
      expect(File.stat(transferer.known_hosts_file).mode & 0o777).to eq(0o600)
    end

    it '検証を通らないファイル名が DB に入っていても転送しない' do
      # 制約を外して不正な名前を入れ、転送側でも弾くことを確かめる
      ActiveRecord::Base.connection.execute('ALTER TABLE workfiles DROP CONSTRAINT workfiles_filename_format')
      workfile.update_columns(filename: 'x;touch tmp/marker;echo') # rubocop:disable Rails/SkipsModelValidations
      allow(transferer).to receive(:system).and_return(true)

      transferer.transfer_files

      expect(transferer).not_to have_received(:system)
    end

    it 'RSYNC_KNOWN_HOSTS がなければ、初回の鍵を data/.ssh/known_hosts に記録する方式（accept-new）で接続する' do
      ENV['RSYNC_KNOWN_HOSTS'] = nil
      allow(transferer).to receive(:system).and_return(true)

      transferer.transfer_files

      expect(transferer).to have_received(:system).with(
        'rsync', '-avhz', '--protect-args', '-e',
        a_string_including('StrictHostKeyChecking=accept-new',
                           "UserKnownHostsFile=#{Rails.root.join('data/.ssh/known_hosts')}"),
        anything, anything
      )
      expect(File).to be_directory(Rails.root.join('data/.ssh'))
    end

    it 'RSYNC_PASS_FILE がなければ転送しない' do
      ENV['RSYNC_PASS_FILE'] = nil
      allow(transferer).to receive(:system)

      expect { transferer.transfer_files }.to raise_error(WorkfileTransferer::ConfigurationError)
      expect(transferer).not_to have_received(:system)
    end
  end

  describe 'インスタンスの作成' do
    it '鍵ファイルを書き出さない' do
      FileUtils.rm_f(transferer.rsync_keyfile)

      WorkfileTransferer.new

      expect(File).not_to exist(transferer.rsync_keyfile)
    end
  end
end
