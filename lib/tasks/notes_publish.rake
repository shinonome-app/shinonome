# frozen_string_literal: true

# 底本と関連サイトの備考を、非公開の memo から、公開する note へ移す
#
# original_books と sites に note を足したあと、既存の備考 (memo) のうち公開してよいものを移すためのタスク。
# 何を移し、何を残すかは NotePublisher。
#
# Usage:
#   bundle exec rake notes:publish              # 何をするかを表示するだけ (移さない)
#   bundle exec rake notes:publish APPLY=true   # 実際に移す
#
# Parameters:
#   APPLY - true なら実際に移す (default: false。表示するだけ)
#   KEEP  - memo に残す ID を書いた YAML (default: lib/tasks/notes_publish_keep.yml)
#   LIST  - 1 件ずつの一覧 (TSV) を書き出すファイル。備考の本文が入るので、公開する場所に置かない
#
# 上書きはしない。すでに note のあるものは、何もせずに一覧に出す。

namespace :notes do
  desc 'Move the notes of original books and sites from the secret memo to the public note'
  task publish: :environment do
    apply = ENV.fetch('APPLY', 'false').downcase == 'true'
    keep_path = ENV['KEEP'].presence || Rails.root.join('lib/tasks/notes_publish_keep.yml')
    keep = YAML.load_file(keep_path) || {}
    publisher = NotePublisher.new(dry_run: !apply,
                                  keep_original_book_ids: Array(keep['original_books']),
                                  keep_site_ids: Array(keep['sites']))

    puts "memo に残す ID: #{keep_path}"
    puts apply ? '備考を移します。' : '確認だけです (移しません)。移すときは APPLY=true を付けてください。'
    puts

    labels = {
      published: apply ? '移した' : '移す予定',
      kept: 'memo に残す (KEEP にある)',
      unpublished: 'memo に残す (公開中でない)',
      has_note: 'すでに note がある (何もしていない)'
    }
    results = { '底本' => publisher.publish_original_books, '関連サイト' => publisher.publish_sites }

    results.each do |name, list|
      counts = list.map(&:status).tally
      puts "#{name}: memo のあるもの #{list.size}"
      labels.each { |status, label| puts "  #{label}: #{counts[status].to_i}" }
    end

    conflicts = results.flat_map { |name, list| list.select { |r| r.status == :has_note }.map { |r| [name, r] } }
    conflicts.each { |name, r| puts "すでに note がある: #{name} #{r.record.id}" }

    if ENV['LIST'].present?
      File.open(ENV['LIST'], 'w') do |f|
        f.puts %w[種類 ID 作品ID 扱い 備考].join("\t")
        results.each do |name, list|
          list.each do |r|
            work_id = r.record.respond_to?(:work_id) ? r.record.work_id : nil
            f.puts [name, r.record.id, work_id, labels[r.status], r.memo.gsub(/\r?\n/, '\n').delete("\t")].join("\t")
          end
        end
      end
      puts
      puts "一覧: #{ENV['LIST']}"
    end

    exit 1 if conflicts.any?
  end
end
