# frozen_string_literal: true

# 組版変換のレコードがないのに残っている、変換結果と入力のファイルを消す
#
# 以前は、組版変換を削除してもファイル (data/typesettings/<日付>/file_<ID>.html と source_<ID>.txt) が
# 残っていた。それを掃除するためのタスク。何を消すかは TypesettingFileCleaner。
#
# Usage:
#   bundle exec rake typesettings:clean_files              # 消すファイルを表示するだけ (消さない)
#   bundle exec rake typesettings:clean_files APPLY=true   # 実際に消す
#
# Parameters:
#   APPLY - true なら実際に消す (default: false。表示するだけ)

namespace :typesettings do
  desc 'Remove the files of typesettings whose records are already deleted'
  task clean_files: :environment do
    apply = ENV.fetch('APPLY', 'false').downcase == 'true'
    cleaner = TypesettingFileCleaner.new(dry_run: !apply)

    puts "対象: #{cleaner.base_dir}"
    puts apply ? 'ファイルを消します。' : '確認だけです (消しません)。消すときは APPLY=true を付けてください。'
    puts

    paths = cleaner.clean
    paths.each { |path| puts path.relative_path_from(cleaner.base_dir) }
    puts "#{apply ? '消した' : '消す予定の'}ファイル: #{paths.size}"
  end
end
