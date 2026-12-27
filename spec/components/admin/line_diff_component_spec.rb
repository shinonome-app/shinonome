# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::LineDiffComponent, type: :component do
  def render_diff(old_text, new_text)
    render_inline(Admin::LineDiffComponent.new(diff: LineDiffBuilder.new(old_text, new_text).build))
  end

  it '消えた行と増えた行を、印と行番号をつけて出す' do
    component = render_diff("a\nb\n", "a\nB\n")

    removed = component.css('tr[data-diff-line="removed"] td').map(&:text)
    added = component.css('tr[data-diff-line="added"] td').map(&:text)
    expect(removed).to eq(['2', '', '-', 'b'])
    expect(added).to eq(['', '2', '+', 'B'])
    expect(component.text).to include('増えた行: 1').and include('消えた行: 1')
  end

  it 'HTML はタグとして解釈させず、文字のまま出す' do
    component = render_diff('', '<script>alert(1)</script>')

    expect(component.css('script')).to be_empty
    expect(component.css('tr[data-diff-line="added"] td').last.text).to eq('<script>alert(1)</script>')
  end

  it '差分がなければ、そう書く' do
    expect(render_diff("a\n", "a\n").text).to include('差分はありません。')
  end
end
