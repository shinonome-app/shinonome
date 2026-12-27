# frozen_string_literal: true

module Admin
  # 操作の記録の一覧
  class OperationLogsTableComponent < ViewComponent::Base
    def initialize(operation_logs:)
      super()
      @header = %w[日時 管理者 操作 内容 IPアドレス]
      @operation_logs = operation_logs
    end
  end
end
