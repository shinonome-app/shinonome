# frozen_string_literal: true

module Admin
  class ApplicationController < ActionController::Base
    # default limit, used by search result pages and others
    LIST_LIMIT = 50

    include AdminAuthentication
    include OperationLogging

    add_flash_types :success
  end
end
