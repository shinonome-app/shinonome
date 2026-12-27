# frozen_string_literal: true

require 'rails_helper'

RSpec.describe LineDiffBuilder do
  def diff_of(old_text, new_text, **)
    LineDiffBuilder.new(old_text, new_text, **).build
  end

  def rows(hunk)
    hunk.map { |line| [line.kind, line.old_number, line.new_number, line.text] }
  end

  it '同じ文章なら違いはない' do
    diff = diff_of("a\nb\n", "a\nb\n")

    expect(diff).not_to be_changed
    expect(diff.hunks).to be_empty
  end

  it '変わった行を、消えた行と増えた行の組にして、前後の行と行番号をつけて返す' do
    diff = diff_of("a\nb\nc\n", "a\nB\nc\n")

    expect(diff).to be_changed
    expect([diff.added_count, diff.removed_count]).to eq([1, 1])
    expect(diff.hunks.map { |hunk| rows(hunk) }).to eq(
      [[[:same, 1, 1, 'a'], [:removed, 2, nil, 'b'], [:added, nil, 2, 'B'], [:same, 3, 3, 'c']]]
    )
  end

  it '続けて変わった行は、消えた行をまとめて先に、増えた行をそのあとに置く' do
    diff = diff_of("a\nb\nc\n", "x\ny\nc\n")

    expect(rows(diff.hunks.first).map(&:first)).to eq(%i[removed removed added added same])
  end

  it '増えただけの行、消えただけの行も返す' do
    added = diff_of("a\n", "a\nb\n")
    removed = diff_of("a\nb\n", "a\n")

    expect(rows(added.hunks.first)).to eq([[:same, 1, 1, 'a'], [:added, nil, 2, 'b']])
    expect(rows(removed.hunks.first)).to eq([[:same, 1, 1, 'a'], [:removed, 2, nil, 'b']])
  end

  it '変わった行から離れた行は出さず、離れた変更は別のまとまりにする' do
    old_lines = (1..30).map { |n| "line #{n}" }
    new_lines = old_lines.dup
    new_lines[1] = 'changed 2'
    new_lines[24] = 'changed 25'

    diff = diff_of(old_lines.join("\n"), new_lines.join("\n"), context_lines: 2)

    expect(diff.hunks.size).to eq(2)
    expect(diff.hunks.first.map(&:text)).to eq(['line 1', 'line 2', 'changed 2', 'line 3', 'line 4'])
    expect(diff.hunks.last.map(&:text)).to eq(['line 23', 'line 24', 'line 25', 'changed 25', 'line 26', 'line 27'])
  end

  it '前後の行が重なる変更は 1 つのまとまりにする' do
    old_lines = (1..10).map { |n| "line #{n}" }
    new_lines = old_lines.dup
    new_lines[2] = 'changed 3'
    new_lines[6] = 'changed 7'

    diff = diff_of(old_lines.join("\n"), new_lines.join("\n"), context_lines: 2)

    expect(diff.hunks.size).to eq(1)
  end

  it '行末が CRLF か LF かは区別しない (フォームから送られた文章は CRLF になる)' do
    expect(diff_of("a\nb\n", "a\r\nb\r\n")).not_to be_changed
  end

  it 'nil は空の文章として扱う (公開中の内容がないとき)' do
    diff = diff_of(nil, "a\nb\n")

    expect([diff.added_count, diff.removed_count]).to eq([2, 0])
  end
end
