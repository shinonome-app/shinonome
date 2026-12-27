# frozen_string_literal: true

module Admin
  # 行ごとの差分 (LineDiffBuilder の結果) を表にして出す
  class LineDiffComponent < ViewComponent::Base
    ROW_CLASSES = {
      same: 'bg-white text-gray-700',
      removed: 'bg-red-50 text-red-900',
      added: 'bg-green-50 text-green-900'
    }.freeze

    SIGNS = { same: '', removed: '-', added: '+' }.freeze

    # diff: LineDiffBuilder::Result
    def initialize(diff:)
      super()
      @diff = diff
    end

    attr_reader :diff

    def row_class(line) = ROW_CLASSES.fetch(line.kind)

    def sign(line) = SIGNS.fetch(line.kind)
  end
end
