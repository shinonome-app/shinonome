# frozen_string_literal: true

# Chrome 158 以降は、ページ遷移で破棄された要素を参照すると stale element reference ではなく
# "unknown error: unhandled inspector error: ... Node with given id does not belong to the document"
# を返す。Capybara は UnknownError を待機・再試行の対象にしていないため、
# click_on の直後の have_content などが遷移中に即座に失敗する。
#
# このメッセージの UnknownError だけを StaleElementReferenceError に読み替え、
# Capybara の synchronize が従来どおり再試行できるようにする。
module SeleniumChrome158StaleNodeFix
  DETACHED_NODE_MESSAGE = 'Node with given id does not belong to the document'

  def execute(...)
    super
  rescue Selenium::WebDriver::Error::UnknownError => e
    raise unless e.message.include?(DETACHED_NODE_MESSAGE)

    raise Selenium::WebDriver::Error::StaleElementReferenceError, e.message
  end
end

Selenium::WebDriver::Remote::Bridge.prepend(SeleniumChrome158StaleNodeFix)
