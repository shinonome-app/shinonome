# frozen_string_literal: true

require_relative '../../lib/middleware/admin_oidc_strategy'

# 管理者のログインは、外部の IdP（OpenID Connect）に任せる（OmniAuth）。
#
#   POST /admin/auth/oidc           IdP へリダイレクト（OmniAuth が処理する）
#   GET  /admin/auth/oidc/callback  IdP からの戻り先（OmniAuth が検証してから Admin::SessionsController#create へ）
#   GET  /admin/auth/failure        認証が成立しなかったとき（Admin::Sessions::FailuresController#show）
#
# どの IdP を使うかは設定だけで決まる（OIDC_ISSUER、OIDC_CLIENT_ID、OIDC_CLIENT_SECRET）。
# IdP にはクライアント（ウェブアプリケーション）を登録し、リダイレクト URI に
#   https://<ホスト名>/<RAILS_ADMIN_PATH>/auth/oidc/callback
# を指定する。
#
# IdP に求めるのは次の 2 点。
# - OpenID Connect Discovery に対応していること
# - email と email_verified のクレームを返すこと（確認済みでないアドレスではログインさせない）
#
# 誰がログインできるかは、IdP ではなくこのアプリが決める。
# - メールアドレスが管理者（Shinonome::User）として登録されていること
# - ADMIN_EMAIL_PATTERNS があれば、そのいずれかに合うアドレスであること
app_config = Rails.application.config

# パターンは「*@example.org」のように、メールアドレスの形で書く
invalid_patterns = app_config.x.admin_email_patterns.grep_v(/\A[^@\s]+@[^@\s]+\z/)
raise "ADMIN_EMAIL_PATTERNS の書き方が正しくありません: #{invalid_patterns.join(', ')}" if invalid_patterns.any?

OmniAuth.config.path_prefix = "/#{app_config.x.admin_path}/auth".squeeze('/')
OmniAuth.config.logger = Rails.logger
# 開発環境でも例外にせず、本番と同じく /admin/auth/failure へ送る
OmniAuth.config.failure_raise_out_environments = []

# IdP へのリダイレクトを始める POST を、Rails のフォームと同じ CSRF トークン（セッションの _csrf_token）で検査する。
# テスト環境のように Rails 側の検査を切っているときは、フォームにトークンが入らないので合わせて切る。
OmniAuth.config.request_validation_phase =
  if app_config.action_controller.allow_forgery_protection == false
    nil
  else
    OmniAuth::AuthenticityTokenProtection.new(key: :_csrf_token)
  end

# IdP に渡す戻り先の URL はリクエストのホスト名から組み立てる。
# 本番では Rails（config.hosts）が先にホスト名を検査しているが、OmniAuth にも同じ一覧を渡しておく。
if Rails.env.production?
  OmniAuth.config.allowed_hosts = app_config.hosts.grep(String).map do |host|
    # Rails の「.example.com」は example.com とそのサブドメインを表す
    host.start_with?('.') ? /(?:.+\.)?#{Regexp.escape(host.delete_prefix('.'))}/ : host
  end + app_config.hosts.grep(Regexp)
end

# IdP への問い合わせ（Discovery、トークンの取得）で、応答のない IdP を待ち続けない
OpenIDConnect.http_config do |faraday|
  faraday.options.open_timeout = 5
  faraday.options.timeout = 10
end

# IdP の設定がそろっていれば OpenID Connect でログインする。
# そろっていないとき、開発環境では、入力したメールアドレスでログインできる OmniAuth の developer ストラテジーを
# 代わりに使う（development 以外では有効にしない）。それ以外の環境ではログインできない。
oidc_configured = [app_config.x.oidc_issuer, app_config.x.oidc_client_id, app_config.x.oidc_client_secret].all?
login_provider =
  if oidc_configured
    :oidc
  elsif Rails.env.development?
    :developer
  end
app_config.x.admin_login_provider = login_provider

Rails.application.config.middleware.use OmniAuth::Builder do
  case login_provider
  when :oidc
    provider Middleware::AdminOidcStrategy,
             issuer: app_config.x.oidc_issuer,
             client_options: { identifier: app_config.x.oidc_client_id, secret: app_config.x.oidc_client_secret }
  when :developer
    provider :developer, fields: [:email]
  end
end
