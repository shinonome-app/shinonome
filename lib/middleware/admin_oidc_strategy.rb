# frozen_string_literal: true

require 'omniauth_openid_connect'

module Middleware
  # 管理者のログインに使う OpenID Connect のストラテジー（OmniAuth）。
  #
  # IdP は、発行元の URL（issuer）とクライアントの ID・シークレットだけで決まる。
  # エンドポイントと署名の鍵は Discovery（<issuer>/.well-known/openid-configuration）で取得し、
  # 特定の IdP に固有のパラメータやクレームは使わない。
  class AdminOidcStrategy < OmniAuth::Strategies::OpenIDConnect
    # IdP との通信と、返ってきたトークンの検証で起きる例外
    PROVIDER_ERRORS = [::OpenIDConnect::Exception, ::JSON::JWT::Exception, ::Faraday::Error].freeze

    option :name, 'oidc'
    option :discovery, true
    option :response_type, :code
    # メールアドレスだけを受け取る
    option :scope, %i[openid email]
    # 毎回アカウントを選ばせる。登録外のアカウントで入ってしまっても選び直せる
    option :prompt, :select_account
    option :pkce, true

    # IdP に問い合わせられないときも、例外にせず /admin/auth/failure へ送る
    def request_phase
      super
    rescue *PROVIDER_ERRORS => e
      fail!(:provider_unavailable, e)
    end

    # ID トークンの検証（署名、発行元、nonce、期限など）に失敗したときも同じ
    def callback_phase
      super
    rescue *PROVIDER_ERRORS => e
      fail!(:invalid_response, e)
    end

    private

    # IdP に渡す戻り先の URL。設定には持たず、リクエストのホスト名から組み立てる
    # （ホスト名は Rails の config.hosts と OmniAuth.config.allowed_hosts が検査している）。
    # リクエストのパラメータでは変えさせない。
    def redirect_uri
      full_host + callback_path
    end
  end
end
