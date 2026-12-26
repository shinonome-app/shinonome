# frozen_string_literal: true

require 'active_support/core_ext/integer/time'

Rails.application.configure do
  # Settings specified here will take precedence over those in config/application.rb.

  # Code is not reloaded between requests.
  config.enable_reloading = false

  # Eager load code on boot for better performance and memory savings (ignored by Rake tasks).
  config.eager_load = true

  # Full error reports are disabled.
  config.consider_all_requests_local = false

  # Turn on fragment caching in view templates.
  config.action_controller.perform_caching = true

  # Cache assets for far-future expiry since they are all digest stamped.
  config.public_file_server.headers = { 'cache-control' => "public, max-age=#{1.year.to_i}" }

  # Enable serving of images, stylesheets, and JavaScripts from an asset server.
  # config.asset_host = "http://assets.example.com"

  # Store uploaded files on the local file system (see config/storage.yml for options).
  # Phase 3: ActiveStorage設定は移行用rakeタスクでのみ使用
  config.active_storage.service = :local if defined?(ActiveStorage)

  # Assume all access to the app is happening through a SSL-terminating reverse proxy.
  config.assume_ssl = true

  # Force all access to the app over SSL, use Strict-Transport-Security, and use secure cookies.
  config.force_ssl = true

  # Skip http-to-https redirect for the default health check endpoint.
  # config.ssl_options = { redirect: { exclude: ->(request) { request.path == "/up" } } }

  # Log to STDOUT with the current request id as a default log tag.
  config.log_tags = [:request_id]
  config.logger   = ActiveSupport::TaggedLogging.logger($stdout)

  # Change to "debug" to log everything (including potentially personally-identifiable information!)
  config.log_level = ENV.fetch('RAILS_LOG_LEVEL', 'info')

  # Prevent health checks from clogging up the logs.
  config.silence_healthcheck_path = '/up'

  # メール送信方式。MAIL_DELIVERY_METHOD=smtp のときのみ SMTP で実際に送信する。
  # それ以外（staging等）は tmp/mails にファイルとして保存する（Webからは参照できない）。
  #
  # 接続先は環境変数で指定する。
  #   SMTP_ADDRESS   : SMTP サーバ（必須）
  #   SMTP_PORT      : ポート（既定 587）。STARTTLS が使えないサーバには送らない
  #   SMTP_DOMAIN    : HELO で名乗るドメイン
  #   SMTP_USER_NAME : 指定したときだけ SMTP 認証をする。パスワードは SMTP_PASSWORD（必須）
  # Google Workspace の SMTP リレーを送信元 IP で認証する場合は、SMTP_USER_NAME を指定しない。
  if ENV['MAIL_DELIVERY_METHOD'] == 'smtp'
    smtp_settings = {
      address: ENV.fetch('SMTP_ADDRESS'),
      port: ENV.fetch('SMTP_PORT', 587).to_i,
      domain: ENV.fetch('SMTP_DOMAIN', nil),
      enable_starttls: true
    }
    if ENV['SMTP_USER_NAME'].present?
      smtp_settings.merge!(
        authentication: :plain,
        user_name: ENV.fetch('SMTP_USER_NAME'),
        password: ENV.fetch('SMTP_PASSWORD')
      )
    end
    config.action_mailer.delivery_method = :smtp
    config.action_mailer.smtp_settings = smtp_settings.compact
  else
    config.action_mailer.delivery_method = :file
    config.action_mailer.file_settings = { location: Rails.root.join('tmp/mails') }
  end

  # Don't log any deprecations.
  config.active_support.report_deprecations = false

  # Replace the default in-process memory cache store with a durable alternative.
  # config.cache_store = :mem_cache_store

  # Replace the default in-process and non-durable queuing backend for Active Job.
  # config.active_job.queue_adapter = :resque

  # Ignore bad email addresses and do not raise email delivery errors.
  # Set this to true and configure the email server for immediate delivery to raise delivery errors.
  # config.action_mailer.raise_delivery_errors = false

  # Set host to be used by links generated in mailer templates.
  config.action_mailer.default_url_options = { host: 'reception.aozora.gr.jp' }

  # Specify outgoing SMTP server. Remember to add smtp/* credentials via rails credentials:edit.
  # config.action_mailer.smtp_settings = {
  #   user_name: Rails.application.credentials.dig(:smtp, :user_name),
  #   password: Rails.application.credentials.dig(:smtp, :password),
  #   address: "smtp.example.com",
  #   port: 587,
  #   authentication: :plain
  # }

  # Enable locale fallbacks for I18n (makes lookups for any locale fall back to
  # the I18n.default_locale when a translation cannot be found).
  config.i18n.fallbacks = true

  # Do not dump schema after migrations.
  config.active_record.dump_schema_after_migration = false

  # Only use :id for inspections in production.
  config.active_record.attributes_for_inspect = [:id]

  # Enable DNS rebinding protection and other `Host` header attacks.
  # staging も RAILS_ENV=production で動くため、どちらのホスト名も通す。
  # ほかに足すホストは RAILS_ALLOWED_HOSTS（カンマ区切り）で渡す。
  config.hosts = [
    /\A([a-z0-9-]+\.)?aozora-renewal\.cloud\z/,
    'reception.aozora.gr.jp',
    *ENV.fetch('RAILS_ALLOWED_HOSTS', '').split(',').map(&:strip).reject(&:empty?)
  ]

  # kamal-proxy のヘルスチェックはコンテナに直接届き、Host が公開ホスト名にならないため除外する。
  config.host_authorization = { exclude: ->(request) { request.path == '/up' } }
end
