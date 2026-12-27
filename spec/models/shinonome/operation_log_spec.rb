# frozen_string_literal: true

# == Schema Information
#
# Table name: operation_logs
#
#  id         :bigint           not null, primary key
#  action     :string           not null
#  detail     :text
#  remote_ip  :string
#  user_email :string
#  created_at :datetime         not null
#  user_id    :bigint
#
# Indexes
#
#  index_operation_logs_on_created_at  (created_at)
#  index_operation_logs_on_user_id     (user_id)
#
require 'rails_helper'

RSpec.describe Shinonome::OperationLog do
  let(:operation_log) { Shinonome::OperationLog.create!(action: 'login', user_email: 'taro@example.com') }

  it '決めてある操作だけを記録できる' do
    expect(Shinonome::OperationLog.new(action: 'login')).to be_valid
    expect(Shinonome::OperationLog.new(action: 'unknown')).not_to be_valid
  end

  it '操作の名前を返す' do
    expect(operation_log.action_name).to eq('ログイン')
  end

  it '書き換えられない' do
    expect { operation_log.update!(detail: 'changed') }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end

  it '削除できない' do
    expect { operation_log.destroy! }.to raise_error(ActiveRecord::ReadOnlyRecord)
  end

  it '管理者を削除しても残る' do
    user = create(:user)
    log = Shinonome::OperationLog.create!(action: 'login', user_id: user.id, user_email: user.email)

    user.destroy!

    expect(log.reload).to have_attributes(user_id: user.id, user_email: user.email, user: nil)
  end
end
