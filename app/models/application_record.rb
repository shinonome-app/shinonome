# frozen_string_literal: true

# アプリ内のベースとなるARクラス
class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # URL として保存できる値。http か https で始まり、空白を含まないこと。
  # 値の全体を照合する（途中に URL を含むだけの文字列は通さない）
  HTTP_URL_FORMAT = %r{\Ahttps?://\S+\z}i

  # terms（列名 => 文字列）のうち、どれかの列が対応する文字列を含むレコードを返す。
  # 文字列はそのままの文字として探し（正規表現や % は効かない）、大文字と小文字は区別しない。
  # 空の文字列は条件にしない。すべて空なら 1 件も返さない。
  def self.containing_any(terms)
    conditions = terms.compact_blank.map do |column, text|
      arel_table[column].matches("%#{sanitize_sql_like(text)}%")
    end
    return none if conditions.empty?

    where(conditions.reduce(:or))
  end
end
