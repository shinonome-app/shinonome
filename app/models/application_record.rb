# frozen_string_literal: true

# アプリ内のベースとなるARクラス
class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # URL として保存できる値。http か https で始まり、空白を含まないこと。
  # 値の全体を照合する（途中に URL を含むだけの文字列は通さない）
  HTTP_URL_FORMAT = %r{\Ahttps?://\S+\z}i
end
