# frozen_string_literal: true

require 'json/jwt'
require 'puma'

# テスト用の小さな OpenID Connect の IdP（Rack アプリ）。
#
# Discovery、認可エンドポイント、トークンエンドポイント（PKCE とクライアント認証を検査する）、
# UserInfo、JWKS を持ち、手元のポートで実際に HTTP を受ける。
# 特定の IdP をまねたものではなく、仕様にある最小限だけを実装している。
class FakeOidcProvider
  CLIENT_ID = 'shinonome-spec'
  CLIENT_SECRET = 'shinonome-spec-secret'
  # このクライアントに登録されているリダイレクト URI（rack-test の既定のホスト名でのコールバック）。
  # 実際の IdP と同じく、これ以外の戻り先は受け付けない
  REDIRECT_URI = 'http://example.org/admin/auth/oidc/callback'

  # 次のログインで返すアカウント（sub、email、email_verified）
  attr_accessor :account
  # ID トークンのクレームを上書きする（不正なトークンを返す IdP を模擬する）
  attr_accessor :id_token_overrides
  # ID トークンの署名に使う鍵（公開している鍵と違うものにすると、署名の検証に失敗する）
  attr_accessor :signing_key

  attr_reader :issuer

  def self.instance
    @instance ||= new
  end

  def initialize
    @published_key = OpenSSL::PKey::RSA.generate(2048)
    @codes = {}
    @access_tokens = {}
    reset!
    @issuer = "http://127.0.0.1:#{start_server}"
  end

  def reset!
    @account = { sub: 'idp-user-1', email: 'taro@example.com', email_verified: true }
    @id_token_overrides = {}
    @signing_key = @published_key
  end

  def call(env)
    request = Rack::Request.new(env)
    case [request.request_method, request.path]
    when ['GET', '/.well-known/openid-configuration'] then json(discovery_document)
    when ['GET', '/jwks'] then json({ keys: [JSON::JWK.new(@published_key.public_key)] })
    when ['GET', '/authorize'] then authorize(request)
    when ['POST', '/token'] then token(request)
    when ['GET', '/userinfo'] then userinfo(request)
    else [404, {}, []]
    end
  end

  private

  # 空いているポートで待ち受ける（system spec が使う Capybara のサーバーとは別に動かす）
  def start_server
    server = Puma::Server.new(self, nil, min_threads: 1, max_threads: 4, log_writer: Puma::LogWriter.null)
    port = server.add_tcp_listener('127.0.0.1', 0).addr[1]
    server.run
    port
  end

  def discovery_document
    {
      issuer:,
      authorization_endpoint: "#{issuer}/authorize",
      token_endpoint: "#{issuer}/token",
      userinfo_endpoint: "#{issuer}/userinfo",
      jwks_uri: "#{issuer}/jwks",
      response_types_supported: ['code'],
      subject_types_supported: ['public'],
      id_token_signing_alg_values_supported: ['RS256']
    }
  end

  # 利用者が IdP の画面でログインを済ませたものとして、すぐに認可コードを付けて戻す
  def authorize(request)
    params = request.params
    valid = params['client_id'] == CLIENT_ID && params['response_type'] == 'code' &&
            params['scope'].to_s.split.include?('openid') && params['redirect_uri'] == REDIRECT_URI
    return json({ error: 'invalid_request' }, status: 400) unless valid

    code = SecureRandom.hex(16)
    @codes[code] = params.slice('nonce', 'code_challenge', 'code_challenge_method')
    [302, { 'location' => "#{REDIRECT_URI}?#{{ code:, state: params['state'] }.to_query}" }, []]
  end

  def token(request)
    grant = @codes.delete(request.params['code'])
    valid = grant && client_authenticated?(request) &&
            request.params['grant_type'] == 'authorization_code' &&
            request.params['redirect_uri'] == REDIRECT_URI &&
            pkce_verified?(grant, request.params['code_verifier'])
    return json({ error: 'invalid_grant' }, status: 400) unless valid

    access_token = SecureRandom.hex(16)
    @access_tokens[access_token] = account
    json({ access_token:, token_type: 'Bearer', expires_in: 300, id_token: id_token(grant['nonce']) })
  end

  def userinfo(request)
    claims = @access_tokens[request.get_header('HTTP_AUTHORIZATION').to_s.delete_prefix('Bearer ')]
    claims ? json(claims) : json({ error: 'invalid_token' }, status: 401)
  end

  # client_secret_basic
  def client_authenticated?(request)
    scheme, credentials = request.get_header('HTTP_AUTHORIZATION').to_s.split(' ', 2)
    scheme == 'Basic' && credentials.to_s.unpack1('m') == "#{CLIENT_ID}:#{CLIENT_SECRET}"
  end

  def pkce_verified?(grant, verifier)
    grant['code_challenge_method'] == 'S256' &&
      grant['code_challenge'] == Base64.urlsafe_encode64(Digest::SHA256.digest(verifier.to_s), padding: false)
  end

  def id_token(nonce)
    now = Time.current.to_i
    claims = { iss: issuer, aud: CLIENT_ID, iat: now, exp: now + 300, nonce: }.merge(account).merge(id_token_overrides)
    jwt = JSON::JWT.new(claims)
    jwt.kid = JSON::JWK.new(@published_key.public_key).thumbprint
    jwt.sign(signing_key, :RS256).to_s
  end

  def json(body, status: 200)
    [status, { 'content-type' => 'application/json' }, [body.to_json]]
  end
end
