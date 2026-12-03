# frozen_string_literal: true

# 作品ファイルを転送する
class WorkfileTransferer
  class ConfigurationError < StandardError; end

  attr_reader :past_days, :future_days, :rsync_keyfile, :server_path

  # RSYNC_KNOWN_HOSTS がないときにホスト鍵を記録しておく場所（data/ はボリュームなのでデプロイ後も残る）
  RECORDED_KNOWN_HOSTS = 'data/.ssh/known_hosts'

  def initialize(past_days: 3, future_days: 0)
    @past_days = past_days
    @future_days = future_days
    @rsync_keyfile = Rails.root.join('tmp/rsync.key')
    @server_path = ENV.fetch('RSYNC_SERVER_PATH', nil)
  end

  def transfer_files
    prepare_ssh_files

    transfer_targets.each do |src_path, remote_path|
      Rails.logger.info("rsync #{src_path} #{remote_path}")

      # シェルを通さず引数を直接渡す。--protect-args で転送先側のシェルにもパスを解釈させない
      next if system('rsync', '-avhz', '--protect-args', '-e', ssh_command, src_path.to_s, remote_path)

      Rails.logger.error("rsync failed: #{src_path} (#{Process.last_status})")
    end
  end

  def output_paths(output_file = Rails.root.join('data/rsync_paths.txt'))
    File.open(output_file, 'w') do |file|
      transfer_targets.each do |src_path, remote_path|
        file.puts "#{src_path};#{remote_path}"
      end
    end

    output_file
  end

  # 転送先のホスト鍵を検証する。
  # - RSYNC_KNOWN_HOSTS があれば、その鍵に固定する（StrictHostKeyChecking=yes）
  # - なければ、初回接続時の鍵を data/.ssh/known_hosts に記録し、以後はその鍵と違えば接続しない（accept-new）
  def ssh_command
    strict = pinned_host_key? ? 'yes' : 'accept-new'
    "ssh -o StrictHostKeyChecking=#{strict} -o UserKnownHostsFile=#{known_hosts_file} -i #{rsync_keyfile}"
  end

  def known_hosts_file
    pinned_host_key? ? Rails.root.join('tmp/rsync_known_hosts') : Rails.root.join(RECORDED_KNOWN_HOSTS)
  end

  def pinned_host_key?
    ENV.fetch('RSYNC_KNOWN_HOSTS', '').present?
  end

  def prepare_known_hosts
    if pinned_host_key?
      write_secret_file(known_hosts_file, 'RSYNC_KNOWN_HOSTS')
    else
      FileUtils.mkdir_p(File.dirname(known_hosts_file), mode: 0o700)
    end
  end

  private

  # [転送元のパス, 転送先のパス] の組を返す。
  # ファイル名は CHECK 制約とモデルの検証で制限しているが、念のためここでも確かめ、条件に合わないものは転送しない
  def transfer_targets
    workfiles = recent_published_works.flat_map(&:workfiles)

    workfiles.filter_map do |workfile|
      src_path = workfile.filesystem.path
      next unless src_path

      unless Workfile::FILENAME_FORMAT.match?(File.basename(src_path))
        Rails.logger.warn("skip workfile with unsafe filename: id=#{workfile.id}")
        next
      end

      [src_path, "#{server_path}/#{src_path.to_s.sub(%r{^.*/data/workfiles/}, '')}"]
    end
  end

  def prepare_ssh_files
    write_secret_file(rsync_keyfile, 'RSYNC_PASS_FILE')
    prepare_known_hosts
  end

  # 環境変数の内容（改行は @NL@ で表す）を、作成時から 0600 のファイルに書き出す
  def write_secret_file(path, env_name)
    content = ENV.fetch(env_name, '')
    raise ConfigurationError, "#{env_name} が設定されていません" if content.blank?

    File.open(path, File::WRONLY | File::CREAT | File::TRUNC, 0o600) do |f|
      f.write(content.gsub('@NL@', "\n"))
    end
    # 既存ファイルを上書きした場合は作成時の権限が効かないため、改めて絞る
    FileUtils.chmod(0o600, path)
  end

  def start_date
    @start_date ||= past_days.days.ago.to_date
  end

  def end_date
    @end_date ||= future_days.days.from_now.to_date
  end

  def recent_published_works
    Work.published.includes(:workfiles)
        .where(started_on: start_date..end_date)
        .order('started_on ASC, id ASC')
  end
end
