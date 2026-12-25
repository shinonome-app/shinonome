# frozen_string_literal: true

# 初期値を 0 にして、NULL を許さないようにする
class SetDefaultRevisionCountOnWorkfiles < ActiveRecord::Migration[8.0]
  def up
    execute 'UPDATE workfiles SET revision_count = 0 WHERE revision_count IS NULL'
    change_table :workfiles, bulk: true do |t|
      t.change_default :revision_count, from: nil, to: 0
      t.change_null :revision_count, false
    end
  end

  def down
    change_table :workfiles, bulk: true do |t|
      t.change_null :revision_count, true
      t.change_default :revision_count, from: 0, to: nil
    end
  end
end
