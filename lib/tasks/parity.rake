# frozen_string_literal: true

require 'English'

# komadome / komadome-rs の parity check (dev-db モード) 用に、
# 公開対象データのみを含む data-only dump を生成する。
#
# 設計の前提（重要）:
#   - 出力した dump は public リポジトリ(komadome-parity-data 等)にコミットする想定。
#   - dump に入るのは public_tables に挙げたテーブルだけ。挙げていないテーブルは、
#     あとから追加されたものを含めて dump に入らない。
#   - 挙げたテーブルの中でも、公開サイトに出ない行（非公開の作品とその従属行、
#     下書き、公開日が先のお知らせなど）は消してから dump する。
#   - work_status_id が公開対象(1=公開, 3..11=作業中として公開)以外の作品は
#     公開サイトに出ないため、dump には含めてはならない。
#
# 安全策: 一時DBへコピーした上で「一覧にないテーブルを DROP」「公開サイトに出ない行を DELETE」
# してから、一覧のテーブルだけを指定して dump する。
#
# 使い方:
#   bin/rails parity:export_dump                       # 接続中のDBから生成
#   PARITY_DUMP_OUT=/path/parity_dump.sql.gz bin/rails parity:export_dump
#
# 必要権限: 接続ユーザに CREATEDB 権限が必要(一時DBの作成のため)。

namespace :parity do
  desc '公開対象データのみの parity 用 data-only dump を生成する'
  task export_dump: :environment do
    # komadome が公開ページ/作業中ページとして出力する work_status_id。
    # 1=公開, 3..11=入力中〜翻訳中(作業中として公開)。
    # 12=入力取り消しも、現行サイトが作業中の一覧に載せているので、作業中として公開する。
    # 13..15(校了(点検前)/校正受領/公開保留)も作業中として公開する。Work.unpublished と同じ集合。
    # 2=非公開は公開対象外。
    public_status_ids = [1, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]

    # dump に入れるテーブル。komadome / komadome-rs が公開サイトの生成に読むものだけを挙げる。
    # テーブルを足すときは、公開サイトに出ない行や列がないことを確かめ、あれば下の cleanup_sql で消す。
    public_tables = %w[
      booktypes charsets compresstypes file_encodings filetypes kana_types roles work_statuses worker_roles
      works people workers sites base_people person_sites
      work_people work_workers work_sites workfiles original_books bibclasses
      news_entries editable_contents
    ]

    out_path = ENV.fetch('PARITY_DUMP_OUT', Rails.root.join('tmp/parity_dump.sql.gz').to_s)
    tmp_db   = ENV.fetch('PARITY_TMP_DB', 'parity_export_tmp')

    db = ActiveRecord::Base.connection_db_config.configuration_hash
    src_db = db.fetch(:database)
    env = {
      'PGHOST' => db[:host].to_s,
      'PGPORT' => db[:port].to_s,
      'PGUSER' => db[:username].to_s,
      'PGPASSWORD' => db[:password].to_s
    }.compact_blank

    sh_env = ->(cmd) { system(env, *cmd) || abort("command failed: #{cmd.join(' ')}") }

    puts "[parity] source=#{src_db} -> tmp=#{tmp_db} -> #{out_path}"

    # 既存の一時DBを掃除して作り直し
    system(env, 'dropdb', '--if-exists', tmp_db)
    sh_env.call(['createdb', tmp_db])

    begin
      # 1) ソースDBを一時DBへ丸ごとコピー(custom format をパイプで復元)
      puts '[parity] cloning source database...'
      dump = IO.popen(env, ['pg_dump', '-Fc', '--no-owner', '--no-privileges', src_db])
      restore = IO.popen(env, ['pg_restore', '--no-owner', '--no-privileges', '-d', tmp_db], 'wb')
      IO.copy_stream(dump, restore)
      dump.close
      restore.close
      abort('pg_dump/pg_restore failed') unless $CHILD_STATUS.success?

      # 2) 一時DB上で、一覧にないテーブルと、公開サイトに出ない行を削除
      all_tables = parity_query(env, tmp_db, "SELECT tablename FROM pg_tables WHERE schemaname = 'public'")
      missing = public_tables - all_tables
      abort("[parity] tables not found in the database: #{missing.join(', ')}") if missing.any?

      excluded_tables = (all_tables - public_tables).sort
      puts "[parity] excluded tables: #{excluded_tables.join(', ')}"

      # works を参照するテーブルは、列の有無から求める（挙げ忘れで非公開作品の行が残らないように）
      in_list = public_tables.map { |t| "'#{t}'" }.join(', ')
      work_dependent_tables = parity_query(env, tmp_db, <<~SQL.squish)
        SELECT table_name FROM information_schema.columns
        WHERE table_schema = 'public' AND column_name = 'work_id' AND table_name IN (#{in_list})
        ORDER BY table_name
      SQL

      status_csv = public_status_ids.join(',')
      public_works = "SELECT id FROM works WHERE work_status_id IN (#{status_csv})"
      today = Time.zone.today.iso8601

      cleanup_sql = <<~SQL.squish
        BEGIN;
        DROP SCHEMA IF EXISTS shinonome CASCADE;
        #{excluded_tables.map { |t| %(DROP TABLE "#{t.gsub('"', '""')}" CASCADE;) }.join("\n")}
        #{work_dependent_tables.map { |t| "DELETE FROM #{t} WHERE work_id IS NULL OR work_id NOT IN (#{public_works});" }.join("\n")}
        DELETE FROM works WHERE work_status_id NOT IN (#{status_csv});
        DELETE FROM sites
          WHERE id NOT IN (SELECT site_id FROM work_sites) AND id NOT IN (SELECT site_id FROM person_sites);
        DELETE FROM editable_contents WHERE status <> 'published';
        DELETE FROM news_entries WHERE published_on IS NULL OR published_on > DATE '#{today}';
        UPDATE works SET user_id = 0;
        UPDATE people SET updated_by = NULL;
        UPDATE sites SET updated_by = NULL;
        UPDATE workers SET updated_by = NULL;
        COMMIT;
      SQL

      puts "[parity] sanitizing (drop #{excluded_tables.size} tables, keep statuses #{status_csv})..."
      sh_env.call(['psql', '-v', 'ON_ERROR_STOP=1', '-q', '-d', tmp_db, '-c', cleanup_sql])

      # 3) sanitize 済み一時DBから、一覧のテーブルだけを data-only で dump して gzip
      puts "[parity] dumping #{public_tables.size} tables..."
      require 'zlib'
      FileUtils.mkdir_p(File.dirname(out_path))
      table_args = public_tables.map { |t| "--table=public.#{t}" }
      reader = IO.popen(env, ['pg_dump', '--data-only', '--no-owner', '--disable-triggers',
                              '--strict-names', *table_args, tmp_db])
      Zlib::GzipWriter.open(out_path) { |gz| IO.copy_stream(reader, gz) }
      reader.close
      abort('pg_dump (data-only) failed') unless $CHILD_STATUS.success?

      puts "[parity] wrote #{out_path} (#{File.size(out_path)} bytes)"
    ensure
      system(env, 'dropdb', '--if-exists', tmp_db)
    end
  end

  # SQL を実行し、結果の 1 列目を行ごとの配列で返す
  def parity_query(env, db, sql)
    out = IO.popen(env, ['psql', '-At', '-v', 'ON_ERROR_STOP=1', '-d', db, '-c', sql], &:read)
    abort("psql failed: #{sql}") unless $CHILD_STATUS.success?
    out.to_s.split("\n").map(&:strip).reject(&:empty?)
  end
end
