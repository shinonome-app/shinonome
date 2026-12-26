# frozen_string_literal: true

# 作品ファイルを、筆頭著者のディレクトリ (data/workfiles/cards/<筆頭著者の人物ID>/files/) へ移す
#
# 筆頭著者 (Work#first_author) の決め方を「人物 ID が最小の著者」に変えたあと、前の筆頭著者の
# ディレクトリに残っているファイルを移すためのタスク。くわしくは WorkfileMover。
#
# Usage:
#   bundle exec rake workfiles:move_to_first_author              # 何をするかを表示するだけ (移さない)
#   bundle exec rake workfiles:move_to_first_author APPLY=true   # 実際に移す
#   bundle exec rake workfiles:move_to_first_author WORK_IDS=937,1152 APPLY=true
#
# Parameters:
#   APPLY    - true なら実際に移す (default: false。表示するだけ)
#   WORK_IDS - 対象の作品 ID (カンマ区切り)。省略すると、著者が複数いる作品すべて
#   BASE_DIR - cards/ のあるディレクトリ (default: data/workfiles/cards)
#
# 上書きはしない。移動先に同じ名前のファイルがあるもの (conflict)、移動元の候補が複数あるもの (ambiguous) は、
# 何もせずに一覧に出す。1 件でもあれば、終了コードは 1。

namespace :workfiles do
  desc 'Move workfiles left in the directory of another author to that of the first author'
  task move_to_first_author: :environment do
    apply = ENV.fetch('APPLY', 'false').downcase == 'true'
    options = { dry_run: !apply }
    options[:base_dir] = ENV['BASE_DIR'] if ENV['BASE_DIR'].present?
    mover = WorkfileMover.new(**options)

    puts "保存先: #{mover.base_dir}"
    puts apply ? 'ファイルを移します。' : '確認だけです (移しません)。移すときは APPLY=true を付けてください。'
    puts

    results =
      if ENV['WORK_IDS'].present?
        ids = ENV['WORK_IDS'].split(',').map(&:to_i)
        Work.where(id: ids).order(:id).flat_map { |work| mover.move_files_of(work) }
      else
        mover.move_all
      end

    labels = { moved: apply ? '移した' : '移す予定', conflict: '移動先にもある', ambiguous: '移動元の候補が複数' }
    results.each do |r|
      next unless labels.key?(r.status)

      line = "#{labels[r.status]}: 作品 #{r.workfile.work_id} ファイル #{r.workfile.id}"
      line += " #{r.from} -> #{r.to}" if r.from
      line += " (#{r.note})" if r.note
      puts line
    end

    counts = results.map(&:status).tally
    puts
    puts "調べたファイル: #{results.size}"
    puts "  #{labels[:moved]}: #{counts[:moved].to_i}"
    puts "  筆頭著者のディレクトリにある: #{counts[:in_place].to_i}"
    puts "  どこにもない: #{counts[:missing].to_i}"
    puts "  移動先にもある (何もしていない): #{counts[:conflict].to_i}"
    puts "  移動元の候補が複数 (何もしていない): #{counts[:ambiguous].to_i}"

    exit 1 if counts.values_at(:conflict, :ambiguous).compact.sum.positive?
  end
end
