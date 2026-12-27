# frozen_string_literal: true

require 'diff/lcs'

# 2 つの文章を行ごとに比べ、変わった行とその前後だけを取り出す。
#
#   diff = LineDiffBuilder.new(old_text, new_text).build
#   diff.changed?       # 違いがあるか
#   diff.hunks          # 変わったところのまとまり。それぞれ Line の配列
#
# 行末の改行は CRLF と LF を区別しない（フォームから送られた文章は CRLF になるため、
# 区別すると全部の行が変わったことになる）。
class LineDiffBuilder
  # 変わった行の前後に出す、変わっていない行の数
  CONTEXT_LINES = 3

  # kind は :same / :removed / :added。行番号は 1 始まりで、その側にない行は nil
  Line = Data.define(:kind, :old_number, :new_number, :text) do
    def same? = kind == :same
    def removed? = kind == :removed
    def added? = kind == :added
  end

  Result = Data.define(:hunks, :added_count, :removed_count) do
    def changed? = added_count.positive? || removed_count.positive?
  end

  def initialize(old_text, new_text, context_lines: CONTEXT_LINES)
    @old_lines = old_text.to_s.lines(chomp: true)
    @new_lines = new_text.to_s.lines(chomp: true)
    @context_lines = context_lines
  end

  def build
    lines = diff_lines
    Result.new(hunks: hunks_of(lines), added_count: lines.count(&:added?), removed_count: lines.count(&:removed?))
  end

  private

  # 全部の行を、古い側の行・新しい側の行の順に並べる。続けて変わった行は、
  # 消えた行をまとめて先に、増えた行をそのあとに置く（1 行ずつ交互にしない）。
  def diff_lines
    lines = []
    removed = []
    added = []
    Diff::LCS.sdiff(@old_lines, @new_lines).each do |change|
      if change.action == '='
        lines.concat(removed, added)
        removed = []
        added = []
        lines << Line.new(:same, change.old_position + 1, change.new_position + 1, change.old_element)
      else
        removed << Line.new(:removed, change.old_position + 1, nil, change.old_element) unless change.action == '+'
        added << Line.new(:added, nil, change.new_position + 1, change.new_element) unless change.action == '-'
      end
    end
    lines.concat(removed, added)
  end

  # 変わった行と、その前後 @context_lines 行ずつ。範囲が重なるか隣り合うものは 1 つにまとめる
  def hunks_of(lines)
    ranges = []
    lines.each_index do |index|
      next if lines[index].same?

      from = [index - @context_lines, 0].max
      to = [index + @context_lines, lines.size - 1].min
      if ranges.any? && from <= ranges.last.last + 1
        ranges[-1] = (ranges.last.first..to)
      else
        ranges << (from..to)
      end
    end
    ranges.map { |range| lines[range] }
  end
end
