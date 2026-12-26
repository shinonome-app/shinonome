# frozen_string_literal: true

# 作品ファイルを、筆頭著者のディレクトリへ移す
#
# 作品ファイルは data/workfiles/cards/<筆頭著者の人物ID>/files/ に置く (Workfile::Filesystem)。
# 筆頭著者 (Work#first_author) の決め方を「最初に登録された著者」から「人物 ID が最小の著者」に
# 変えたので、著者が複数いて、その 2 つが違う作品は、ファイルが前の筆頭著者のディレクトリに残っている。
#
# 前の筆頭著者が誰だったかには頼らない。筆頭著者のディレクトリにファイルがなければ、その作品のほかの著者の
# ディレクトリを探し、1 か所にだけあれば、そこから移す。途中まで移した状態で実行し直しても同じ結果になる。
#
# 上書きはしない。筆頭著者のディレクトリと、ほかの著者のディレクトリの両方にファイルがあるとき (conflict)、
# ほかの著者のディレクトリの 2 か所以上にあるとき (ambiguous) は、何もせずに報告する。
class WorkfileMover
  # status:
  #   :moved      移した (dry_run では、移す予定)
  #   :in_place   筆頭著者のディレクトリにある。何もしない
  #   :missing    どの著者のディレクトリにもない (まだ置かれていない、など)。何もしない
  #   :conflict   筆頭著者のディレクトリと、ほかの著者のディレクトリの両方にある。何もしない
  #   :ambiguous  筆頭著者のディレクトリになく、ほかの著者のディレクトリの 2 か所以上にある。何もしない
  Result = Struct.new(:workfile, :status, :from, :to, :note, keyword_init: true)

  STATUSES = %i[moved in_place missing conflict ambiguous].freeze

  attr_reader :base_dir, :dry_run

  # base_dir: cards/ のあるディレクトリ。dry_run: true なら、移さずに、何をするかだけを返す
  def initialize(base_dir: Rails.root.join('data/workfiles/cards'), dry_run: true)
    @base_dir = Pathname.new(base_dir)
    @dry_run = dry_run
  end

  # 著者が複数いる作品のファイルを調べ、必要なら移す。Result の配列を返す
  def move_all
    works_with_several_authors.flat_map { |work| move_files_of(work) }
  end

  # 1 つの作品のファイルを調べ、必要なら移す。Result の配列を返す
  def move_files_of(work)
    first_author = work.first_author
    return [] if first_author.nil?

    other_author_ids = work.work_people.where(role_id: 1).where.not(person_id: first_author.id)
                           .order(:person_id).distinct.pluck(:person_id)

    stored_workfiles(work).map do |workfile|
      move(workfile, first_author.id, other_author_ids)
    end
  end

  private

  # 著者 (role 1) が 2 人以上いる作品。筆頭著者のディレクトリ以外にファイルがありうるのは、これだけ
  def works_with_several_authors
    work_ids = WorkPerson.where(role_id: 1).group(:work_id)
                         .having('COUNT(DISTINCT person_id) > 1').select(:work_id)
    Work.where(id: work_ids).order(:id)
  end

  # ファイルシステムに置くファイル。URL だけのファイル (外部のファイル) は、置いていない
  def stored_workfiles(work)
    work.workfiles.order(:id).reject { |workfile| workfile.url.present? }
  end

  def move(workfile, first_author_id, other_author_ids)
    filename = stored_name(workfile)
    target = path_for(first_author_id, filename)
    sources = other_author_ids.map { |person_id| path_for(person_id, filename) }.select(&:file?)

    if target.exist?
      return result(workfile, :in_place, to: target) if sources.empty?

      return result(workfile, :conflict, from: sources.first, to: target,
                                         note: conflict_note(sources, target))
    end

    case sources.size
    when 0 then result(workfile, :missing, to: target)
    when 1 then move_file(workfile, sources.first, target)
    else result(workfile, :ambiguous, to: target, note: "候補: #{sources.join(', ')}")
    end
  end

  # 置いてあるファイルの名前。DB の制約 (workfiles_filename_format) で、ディレクトリの区切りは含まない。
  # 昔に登録されたファイルは filename が空で、現行サイトの名前 (249.ebk、802_txt.zip など) で置いてある。
  # その名前は Workfile#filename_to_download が決める (公開サイトのリンクと同じ名前)。
  def stored_name(workfile)
    workfile.filename.presence || workfile.filename_to_download || workfile.generate_filename
  end

  def move_file(workfile, source, target)
    unless dry_run
      FileUtils.mkdir_p(target.dirname)
      FileUtils.mv(source, target)
    end

    result(workfile, :moved, from: source, to: target)
  end

  def path_for(person_id, filename)
    base_dir.join(format('%06d', person_id), 'files', filename)
  end

  def conflict_note(sources, target)
    same = sources.all? { |source| FileUtils.identical?(source, target) }
    "#{same ? '中身は同じ' : '中身が違う'}。残っているファイル: #{sources.join(', ')}"
  end

  def result(workfile, status, from: nil, to: nil, note: nil)
    Result.new(workfile:, status:, from:, to:, note:)
  end
end
