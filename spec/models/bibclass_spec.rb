# frozen_string_literal: true

# == Schema Information
#
# Table name: bibclasses
#
#  id         :bigint           not null, primary key
#  name       :text             not null
#  note       :text
#  num        :text             not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  work_id    :bigint           not null
#

require 'rails_helper'

RSpec.describe Bibclass do
  describe '#to_s' do
    it '分類名と分類番号をつなげて返す' do
      expect(Bibclass.new(name: 'NDC', num: '913').to_s).to eq 'NDC 913'
    end
  end
end
