# frozen_string_literal: true

module Admin
  # 操作の記録（Shinonome::OperationLog）の一覧。見るだけで、書き換えも削除もできない
  class OperationLogsController < Admin::ApplicationController
    include Pagy::Backend

    # GET /admin/operation_logs
    def index
      @pagy, @operation_logs = pagy(Shinonome::OperationLog.order(id: :desc), limit: LIST_LIMIT)
    end
  end
end
