# frozen_string_literal: true

# == Schema Information
#
# Table name: sites
#
#  id         :bigint           not null, primary key
#  name       :text             not null
#  note       :text
#  updated_by :bigint
#  url        :text             not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#

require 'rails_helper'

RSpec.describe Site do
  describe 'url' do
    subject { build(:site) }

    it_behaves_like 'an http url attribute'
  end

  describe '#shown_note' do
    it '前後の空白 (全角の空白を含む) を除く。空白だけなら空文字列' do
      expect(Site.new(note: " 作家の記念館\n").shown_note).to eq('作家の記念館')
      expect(Site.new(note: '　').shown_note).to eq('')
      expect(Site.new(note: nil).shown_note).to eq('')
    end
  end
end
