# frozen_string_literal: true

# Chrome 158 以降は、CDP の Storage.clearDataForOrigin に origin: '*' を渡すと
# "invalid argument: * is not a valid URL" で失敗する。Capybara 3.40.0 の ChromeDriver#reset! は
# この呼び出しをするため、ブラウザを使う全テストの後始末で落ちる。
# https://github.com/teamcapybara/capybara/issues/2865
#
# Capybara の修正版が出るまで、'*' での呼び出しだけを置き換える：
# Cookie は Network.clearBrowserCookies で全て消し、local storage はテストサーバーの origin について消す。
module CapybaraChrome158ResetFix
  def execute_cdp(cmd, params = {})
    return super unless cmd == 'Storage.clearDataForOrigin' && params[:origin] == '*'

    super('Network.clearBrowserCookies')

    other_types = params[:storageTypes].to_s.split(',') - ['cookies']
    return if other_types.empty?

    super(cmd, origin: capybara_app_origin, storageTypes: other_types.join(','))
  end

  private

  def capybara_app_origin
    Capybara.app_host || "http://#{Capybara.server_host}:#{Capybara.server_port}"
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(CapybaraChrome158ResetFix)
