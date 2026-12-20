# frozen_string_literal: true

require_relative 'boot'

require 'rails'

# rails/all から、使っていない Action Mailbox、Action Cable、Action Text を除いたもの。
# 読み込むだけでルートができるものがあるので、使わないものは読み込まない。
# - Action Mailbox: 受信用のルート（POST /rails/action_mailbox/...）
# - Action Cable: WebSocket の接続口（/cable。bin/rails routes には出ない）
%w[
  active_record/railtie
  active_storage/engine
  action_controller/railtie
  action_view/railtie
  action_mailer/railtie
  active_job/railtie
  rails/test_unit/railtie
].each { |railtie| require railtie }

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Shinonome
  # アプリクラス
  class Application < Rails::Application
    # ENVの文字列を変換する
    class EnvConverter
      def self.unescape_ustring(str)
        new.unescape_ustring(str)
      end

      def unescape_ustring(str)
        str.gsub(/\\u([0-9A-Fa-f]{4})/) { unescape_uchar(::Regexp.last_match(1)) }
      end

      def unescape_uchar(str)
        [str.to_i(16)].pack('U*')
      end
    end

    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.0

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # ActiveStorage は移行用の rake タスクでしか使わない
    config.active_storage.draw_routes = false

    # sandbox を付けたプレビューからもフォントを読めるようにする（lib/middleware/font_cors_headers.rb）
    require_relative '../lib/middleware/font_cors_headers'
    config.middleware.insert_before ActionDispatch::Static, Middleware::FontCorsHeaders

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
    config.time_zone = 'Asia/Tokyo'
    config.i18n.default_locale = :ja
    config.active_record.default_timezone = :local

    # Modify error form class to support TailwindCSS
    # config.action_view.field_error_proc = proc { |html_tag, _instance| content_tag :div, html_tag, class: 'p-1 bg-red-300 table' }

    config.x.main_site_url = ENV.fetch('MAIN_SITE_URL', nil)
    config.x.site_name = EnvConverter.unescape_ustring(ENV.fetch('SITE_NAME', 'Shinonome'))
    config.x.csv_dir = ENV.fetch('CSV_DIR', Rails.public_path.join('csv'))
    config.x.reception_email = ENV.fetch('RECEPTION_EMAIL', nil)

    # 管理画面のパス
    config.x.admin_path = ENV.fetch('RAILS_ADMIN_PATH', nil) || 'admin'
    # 管理画面のログイン（OpenID Connect）。設定は config/initializers/omniauth.rb
    config.x.oidc_issuer = ENV.fetch('OIDC_ISSUER', nil).presence
    config.x.oidc_client_id = ENV.fetch('OIDC_CLIENT_ID', nil).presence
    config.x.oidc_client_secret = ENV.fetch('OIDC_CLIENT_SECRET', nil).presence
    # 設定すると、いずれかのパターンに合うメールアドレスだけを管理者として認める（カンマ区切り。「*」は任意の文字列）。
    # 本番では *@aozora.gr.jp を設定する。未設定なら、登録されているアドレスであれば形は問わない。
    config.x.admin_email_patterns = ENV.fetch('ADMIN_EMAIL_PATTERNS', '').split(',').map { |pattern| pattern.strip.downcase }.reject(&:empty?)
    # natsuzora templates / subaru contracts は komadome-rs を真の出所とし、
    # `bin/rails natsuzora:sync` で shinonome リポジトリ内に同期する
    # (Rails.root/templates, Rails.root/contracts)。本番デプロイでは
    # 同期済みのコピーを参照するため Rails.root 直下に置く。
    config.x.natsuzora_templates_root = Rails.root.join('templates').to_s
    config.x.natsuzora_contracts_root = Rails.root.join('contracts').to_s

    # make enable assets pipeline
    # config.assets.enabled = true
  end
end
