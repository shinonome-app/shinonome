# frozen_string_literal: true

# == Schema Information
#
# Table name: typesettings
#
#  id                :bigint           not null, primary key
#  comment           :text
#  content           :text
#  original_filename :text
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  user_id           :bigint           not null
#  work_id           :bigint
#
# Indexes
#
#  index_typesettings_on_user_id  (user_id)
#  index_typesettings_on_work_id  (work_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#  fk_rails_...  (work_id => works.id)
#
require 'rails_helper'

RSpec.describe Typesetting do
  describe '削除' do
    let(:typesetting) { Typesetting.create!(user: create(:user), original_filename: 'sample.txt') }

    after { FileUtils.rm_f([typesetting.file_path, typesetting.source_path]) }

    it '変換結果と入力のファイルも消す' do
      FileUtils.mkdir_p(typesetting.file_path.dirname)
      File.binwrite(typesetting.file_path, '<html></html>')
      File.binwrite(typesetting.source_path, 'text')

      typesetting.destroy!

      expect(typesetting.file_path).not_to exist
      expect(typesetting.source_path).not_to exist
    end

    it 'ファイルがなくても削除できる' do
      expect { typesetting.destroy! }.not_to raise_error
    end
  end
end
