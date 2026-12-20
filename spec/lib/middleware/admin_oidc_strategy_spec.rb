# frozen_string_literal: true

require 'rails_helper'

# ほかの spec は OmniAuth のモックを使うので、IdP とのやりとりそのものはここで確かめる。
# テスト用の IdP（spec/support/fake_oidc_provider.rb）を手元のポートで動かし、実際に HTTP で問い合わせる。
RSpec.describe Middleware::AdminOidcStrategy do
  let(:idp) { FakeOidcProvider.instance }
  let(:issuer) { idp.issuer }

  # ストラテジーの手前にセッションを、後ろに omniauth.auth を JSON で返すだけのアプリを置く
  let(:app) do
    strategy = Middleware::AdminOidcStrategy
    options = { issuer:, client_options: { identifier: FakeOidcProvider::CLIENT_ID, secret: FakeOidcProvider::CLIENT_SECRET } }
    Rack::Builder.new do
      use Rack::Session::Cookie, secret: SecureRandom.hex(64)
      use(OmniAuth::Builder) { provider strategy, options }
      run ->(env) { [200, { 'content-type' => 'application/json' }, [env['omniauth.auth'].to_json]] }
    end
  end
  let(:browser) { Rack::Test::Session.new(app) }

  around do |example|
    original_url_builder = SWD.url_builder
    # テスト用の IdP は HTTP で動かす
    SWD.url_builder = URI::HTTP
    OmniAuth.config.test_mode = false
    idp.reset!
    example.run
  ensure
    OmniAuth.config.test_mode = true
    SWD.url_builder = original_url_builder
  end

  # ログインボタンを押して、IdP の認可エンドポイントへのリダイレクトを受け取る
  def start_login(**params)
    browser.post '/admin/auth/oidc', params
    URI(browser.last_response['Location'])
  end

  def authorize_params(uri)
    Rack::Utils.parse_query(uri.query)
  end

  # ブラウザの代わりに IdP の認可エンドポイントを開き、戻り先（コールバック）の URL を受け取る
  def approve_at_idp(authorize_uri)
    URI(Net::HTTP.get_response(authorize_uri)['Location'])
  end

  def open_callback(callback_uri)
    browser.get "#{callback_uri.path}?#{callback_uri.query}"
    browser.last_response
  end

  def login
    open_callback(approve_at_idp(start_login))
  end

  def failure_reason(response)
    Rack::Utils.parse_query(URI(response['Location']).query)['message']
  end

  describe 'IdP へのリダイレクト' do
    it 'Discovery で得た認可エンドポイントへ送る' do
      uri = start_login

      expect(browser.last_response.status).to eq(302)
      expect(uri.to_s).to start_with("#{issuer}/authorize?")
    end

    it 'メールアドレスだけを求め、state、nonce、PKCE を付ける' do
      params = authorize_params(start_login)

      expect(params).to include(
        'client_id' => FakeOidcProvider::CLIENT_ID,
        'response_type' => 'code',
        'scope' => 'openid email',
        'prompt' => 'select_account',
        'code_challenge_method' => 'S256'
      )
      expect(params.values_at('state', 'nonce', 'code_challenge')).to all(be_present)
    end

    it '戻り先は、リクエストのホスト名から組み立てたコールバックの URL にする' do
      browser.header 'Host', 'shinonome.example'

      expect(authorize_params(start_login)['redirect_uri']).to eq('http://shinonome.example/admin/auth/oidc/callback')
    end

    it 'リクエストのパラメータでは、戻り先や scope を変えられない' do
      params = authorize_params(start_login(redirect_uri: 'https://evil.example/', scope: 'openid profile', prompt: 'none'))

      expect(params).to include(
        'redirect_uri' => 'http://example.org/admin/auth/oidc/callback',
        'scope' => 'openid email',
        'prompt' => 'select_account'
      )
    end

    it '特定の IdP に固有のパラメータは付けない' do
      expect(authorize_params(start_login).keys).to match_array(
        %w[client_id response_type scope prompt redirect_uri state nonce code_challenge code_challenge_method]
      )
    end

    context 'IdP に問い合わせられないとき' do
      # 誰も待ち受けていないポート
      let(:issuer) { 'http://127.0.0.1:9' }

      it '例外にせず、失敗として扱う' do
        browser.post '/admin/auth/oidc'

        expect(browser.last_response.status).to eq(302)
        expect(browser.last_response['Location']).to start_with('/admin/auth/failure?')
        expect(failure_reason(browser.last_response)).to eq('provider_unavailable')
      end
    end
  end

  describe 'IdP からの戻り' do
    it 'IdP が返したメールアドレスと、確認済みかどうかを渡す' do
      response = login

      expect(response.status).to eq(200)
      auth = JSON.parse(response.body)
      expect(auth['provider']).to eq('oidc')
      expect(auth['uid']).to eq('idp-user-1')
      expect(auth['info']).to include('email' => 'taro@example.com', 'email_verified' => true)
    end

    it '確認済みでないアドレスは、確認済みでないものとして渡す' do
      idp.account = { sub: 'idp-user-2', email: 'jiro@example.com', email_verified: false }

      auth = JSON.parse(login.body)

      expect(auth['info']).to include('email' => 'jiro@example.com', 'email_verified' => false)
    end

    it 'state が違えば受け付けない' do
      callback = approve_at_idp(start_login)
      callback.query = callback.query.sub(/state=[^&]+/, 'state=forged')

      response = open_callback(callback)

      expect(failure_reason(response)).to eq('csrf_detected')
    end

    it 'ログインを始めていないブラウザでは受け付けない' do
      callback = approve_at_idp(start_login)

      other_browser = Rack::Test::Session.new(app)
      other_browser.get "#{callback.path}?#{callback.query}"

      expect(failure_reason(other_browser.last_response)).to eq('csrf_detected')
    end

    it '利用者が IdP で拒否したときは失敗として扱う' do
      state = authorize_params(start_login)['state']

      browser.get '/admin/auth/oidc/callback', error: 'access_denied', state: state

      expect(failure_reason(browser.last_response)).to eq('access_denied')
    end

    it '公開されている鍵で署名されていない ID トークンは受け付けない' do
      idp.signing_key = OpenSSL::PKey::RSA.generate(2048)

      expect(failure_reason(login)).to eq('invalid_response')
    end

    it '発行元が違う ID トークンは受け付けない' do
      idp.id_token_overrides = { iss: 'https://other-idp.example' }

      expect(failure_reason(login)).to eq('invalid_response')
    end

    it 'ほかのクライアントに向けて発行された ID トークンは受け付けない' do
      idp.id_token_overrides = { aud: 'another-client' }

      expect(failure_reason(login)).to eq('invalid_response')
    end

    it 'nonce が違う ID トークンは受け付けない' do
      idp.id_token_overrides = { nonce: 'forged' }

      expect(failure_reason(login)).to eq('invalid_response')
    end

    it '期限の切れた ID トークンは受け付けない' do
      idp.id_token_overrides = { exp: 1.minute.ago.to_i }

      expect(failure_reason(login)).to eq('invalid_response')
    end

    it 'コールバックの URL は使い回せない' do
      callback = approve_at_idp(start_login)
      expect(open_callback(callback).status).to eq(200)

      # 2 回目は、ブラウザ側の state がすでに消えている
      expect(failure_reason(open_callback(callback))).to eq('csrf_detected')
    end
  end
end
