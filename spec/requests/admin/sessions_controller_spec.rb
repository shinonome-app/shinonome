# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Admin::SessionsController do
  include ActiveSupport::Testing::TimeHelpers

  let!(:user) { create(:user, email: 'taro@example.com') }

  # ログインボタンを押してから、IdP から戻ってくるまで
  def idp_sign_in(email: user.email, **)
    mock_idp_account(email:, **)
    post '/admin/auth/oidc'
    follow_redirect!
  end

  describe 'ログイン画面' do
    it 'ログインボタンを表示する' do
      get admin_sign_in_path

      expect(response).to have_http_status(:ok)
      expect(Capybara.string(response.body)).to have_button('ログイン')
      expect(response.body).to include('action="/admin/auth/oidc"')
    end

    it 'フォームの送信先として外部（IdP）の HTTPS のサイトを許可する（ログイン画面だけ）' do
      get admin_sign_in_path
      expect(response.headers['Content-Security-Policy']).to include("form-action 'self' https:;")

      idp_sign_in
      get admin_works_path
      expect(response.headers['Content-Security-Policy']).to include("form-action 'self';")
    end

    it 'IdP の設定がないときは、ボタンの代わりに案内を表示する' do
      allow(Rails.configuration.x).to receive(:admin_login_provider).and_return(nil)

      get admin_sign_in_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('ログインの設定（OIDC_ISSUER、OIDC_CLIENT_ID、OIDC_CLIENT_SECRET）がされていない')
      expect(Capybara.string(response.body)).to have_no_button
    end

    it 'ログイン済みなら管理画面へ送る' do
      idp_sign_in

      get admin_sign_in_path

      expect(response).to redirect_to(admin_path)
    end
  end

  describe 'ログイン' do
    it '登録されているアドレスのアカウントでログインできる' do
      idp_sign_in

      expect(response).to redirect_to(admin_path)
      get admin_works_path
      expect(response).to have_http_status(:ok)
    end

    it 'アドレスの大文字と小文字の違いは無視する' do
      idp_sign_in(email: 'Taro@Example.com')

      get admin_works_path
      expect(response).to have_http_status(:ok)
    end

    it 'ログイン前に開こうとしたページへ戻る' do
      get admin_workers_path
      expect(response).to redirect_to(admin_sign_in_path)

      idp_sign_in

      expect(response).to redirect_to(admin_workers_path)
    end

    it '登録されていないアドレスではログインできない' do
      idp_sign_in(email: 'jiro@example.com')

      expect(response).to redirect_to(admin_sign_in_path)
      follow_redirect!
      expect(response.body).to include('jiro@example.com は管理者として登録されていません')

      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it 'IdP が確認していないアドレスではログインできない' do
      idp_sign_in(email_verified: false)

      expect(response).to redirect_to(admin_sign_in_path)
      follow_redirect!
      expect(response.body).to include('確認されていない')

      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it 'IdP がアドレスを確認済みかどうかを返さなければ、ログインできない' do
      idp_sign_in(email_verified: nil)

      expect(response).to redirect_to(admin_sign_in_path)
      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it 'email_verified を文字列で返す IdP でもログインできる' do
      idp_sign_in(email_verified: 'true')
      expect(response).to redirect_to(admin_path)
    end

    it 'email_verified が文字列の false ならログインできない' do
      idp_sign_in(email_verified: 'false')

      expect(response).to redirect_to(admin_sign_in_path)
      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it 'IdP での認証に失敗したらログイン画面へ戻す' do
      mock_idp_failure(:access_denied)
      post '/admin/auth/oidc'
      follow_redirect! # コールバック
      follow_redirect! # /admin/auth/failure

      expect(response).to redirect_to(admin_sign_in_path)
      follow_redirect!
      expect(response.body).to include('認証に失敗しました')

      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it '削除された管理者のセッションは使えない' do
      idp_sign_in
      user.destroy!

      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it 'GET ではログインを始められない' do
      mock_idp_account(email: user.email)

      get '/admin/auth/oidc'

      expect(response).to have_http_status(:not_found)
    end

    it '開発用ログインのコールバックは、development 以外では受け付けない' do
      get '/admin/auth/developer/callback', params: { email: user.email }

      expect(response).to have_http_status(:not_found)
      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end
  end

  describe 'メールアドレスの制限（ADMIN_EMAIL_PATTERNS）' do
    let!(:staff) { create(:user, email: 'hanako@aozora.example') }

    # user（taro@example.com）は、制限をかける前から登録されていた、パターンに合わない管理者にあたる
    before { Rails.configuration.x.admin_email_patterns = ['*@aozora.example'] }

    it 'パターンに合うアドレスならログインできる' do
      idp_sign_in(email: staff.email)

      expect(response).to redirect_to(admin_path)
      get admin_works_path
      expect(response).to have_http_status(:ok)
    end

    it '登録されていても、パターンに合わないアドレスではログインできない' do
      idp_sign_in(email: user.email)

      expect(response).to redirect_to(admin_sign_in_path)
      follow_redirect!
      expect(response.body).to include('taro@example.com ではログインできません。*@aozora.example のアドレスのアカウントでログインしてください')

      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it 'パターンに合っても、登録されていないアドレスではログインできない' do
      idp_sign_in(email: 'jiro@aozora.example')

      expect(response).to redirect_to(admin_sign_in_path)
      follow_redirect!
      expect(response.body).to include('jiro@aozora.example は管理者として登録されていません')
    end

    it '似た名前のドメインは通さない' do
      build(:user, email: 'evil@notaozora.example').save!(validate: false)
      idp_sign_in(email: 'evil@notaozora.example')

      expect(response).to redirect_to(admin_sign_in_path)
      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it 'パターンを複数書けば、どれかに合うアドレスでログインできる' do
      Rails.configuration.x.admin_email_patterns = ['*@aozora.example', 'taro@example.com']

      idp_sign_in(email: user.email)

      expect(response).to redirect_to(admin_path)
    end
  end

  describe 'ログインボタンの CSRF 対策' do
    # テスト環境では Rails の検査を切っているので、ここだけ本番と同じ設定にする
    around do |example|
      original_phase = OmniAuth.config.request_validation_phase
      ActionController::Base.allow_forgery_protection = true
      OmniAuth.config.request_validation_phase = OmniAuth::AuthenticityTokenProtection.new(key: :_csrf_token)
      example.run
    ensure
      ActionController::Base.allow_forgery_protection = false
      OmniAuth.config.request_validation_phase = original_phase
    end

    before { mock_idp_account(email: user.email) }

    def login_form_token
      get admin_sign_in_path
      # find_field は hidden の input を対象にしない
      Capybara.string(response.body).find('input[name="authenticity_token"]', visible: :all).value # rubocop:disable Capybara/SpecificFinders
    end

    it 'ログイン画面のトークンがあれば始められる' do
      post '/admin/auth/oidc', params: { authenticity_token: login_form_token }

      expect(response).to redirect_to(admin_auth_callback_url(provider: 'oidc'))
    end

    it 'トークンがなければ始められず、ログイン画面へ戻す' do
      get admin_sign_in_path

      post '/admin/auth/oidc'

      expect(response).to redirect_to(%r{/admin/auth/failure\?message=})
      follow_redirect!
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it 'でたらめなトークンでは始められない' do
      get admin_sign_in_path

      post '/admin/auth/oidc', params: { authenticity_token: 'x' * 88 }

      expect(response).to redirect_to(%r{/admin/auth/failure\?message=})
    end

    it 'コールバックは POST では受け付けない' do
      post admin_auth_callback_path(provider: 'oidc')

      expect(response).to have_http_status(:not_found)
      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end
  end

  describe 'パスワードでのログイン' do
    it 'POST /admin/sign_in は 404 を返す' do
      post '/admin/sign_in', params: { admin_user: { login: user.username, password: 'pass123#' } }

      expect(response).to have_http_status(:not_found)
    end

    it 'パスワードの再設定と変更の画面は 404 を返す' do
      get '/admin/password/new'
      expect(response).to have_http_status(:not_found)

      sign_in(user)
      get '/admin/edit'
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'ログアウト' do
    it 'ログアウト前に控えたセッション Cookie は、ログアウト後に使えない' do
      idp_sign_in
      get admin_works_path
      expect(response).to have_http_status(:ok)
      old_cookie = cookies['_shinonome_session']

      delete admin_sign_out_path

      cookies['_shinonome_session'] = old_cookie
      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it 'ログアウトすると、ほかの端末のセッションも無効になる' do
      mock_idp_account(email: user.email)
      other_device = open_session
      other_device.post '/admin/auth/oidc'
      other_device.follow_redirect!
      other_device.get admin_works_path
      expect(other_device.response).to have_http_status(:ok)

      idp_sign_in
      delete admin_sign_out_path

      other_device.get admin_works_path
      # redirect_to マッチャーはテスト本体のセッションのレスポンスを見るので、location で比べる
      expect(other_device.response.location).to eq(admin_sign_in_url)
    end

    it 'ログインしていなくても、ログアウトはエラーにならない' do
      delete admin_sign_out_path

      expect(response).to redirect_to(admin_sign_in_path)
    end

    it 'ログアウト後に、もう一度ログインできる' do
      idp_sign_in
      delete admin_sign_out_path

      idp_sign_in
      get admin_works_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'タイムアウト' do
    it '最後の操作から 12時間を過ぎるとログアウトされる' do
      idp_sign_in
      get admin_works_path

      travel 12.hours + 1.minute do
        get admin_works_path
        expect(response).to redirect_to(admin_sign_in_path)
        follow_redirect!
        expect(response.body).to include('セッションがタイムアウトしました')

        # 何度開き直しても、ログインするまでは入れない
        get admin_works_path
        expect(response).to redirect_to(admin_sign_in_path)
      end
    end

    it '12時間以内に操作していればログインしたまま' do
      idp_sign_in

      travel 11.hours do
        get admin_works_path
        expect(response).to have_http_status(:ok)
      end
    end

    it '操作するたびに、そこから 12時間に延びる' do
      idp_sign_in

      travel(11.hours) { get admin_works_path }

      travel 22.hours do
        get admin_works_path
        expect(response).to have_http_status(:ok)
      end
    end

    it 'タイムアウトでは session_token を更新しない（ほかの端末を巻き込まない）' do
      idp_sign_in
      get admin_works_path
      token = user.reload.session_token

      travel 12.hours + 1.minute do
        get admin_works_path
      end

      expect(token).to be_present
      expect(user.reload.session_token).to eq(token)
    end
  end

  describe 'ログインからの期限' do
    # 11時間おきに操作を続ける（タイムアウトにはならない）
    def keep_using(from:, hours:)
      (11..hours).step(11) do |elapsed|
        travel_to(from + elapsed.hours) do
          get admin_works_path
          expect(response).to have_http_status(:ok)
        end
      end
    end

    it '操作を続けていても、ログインから 7日を過ぎるとログアウトされる' do
      signed_in_at = Time.current
      idp_sign_in
      keep_using(from: signed_in_at, hours: 165)

      travel_to(signed_in_at + 7.days + 1.minute) do
        get admin_works_path
        expect(response).to redirect_to(admin_sign_in_path)
        follow_redirect!
        expect(response.body).to include('ログインから一定の期間が過ぎたため、ログアウトしました')

        # 何度開き直しても、ログインするまでは入れない
        get admin_works_path
        expect(response).to redirect_to(admin_sign_in_path)
      end
    end

    it 'ログインし直すと、そこから 7日に延びる' do
      signed_in_at = Time.current
      idp_sign_in
      travel_to(signed_in_at + 6.days + 20.hours) { idp_sign_in }

      travel_to(signed_in_at + 7.days + 1.hour) do
        get admin_works_path
        expect(response).to have_http_status(:ok)
      end
    end

    it '期限切れでは session_token を更新しない（ほかの端末を巻き込まない）' do
      signed_in_at = Time.current
      idp_sign_in
      token = user.reload.session_token
      keep_using(from: signed_in_at, hours: 165)

      travel_to(signed_in_at + 7.days + 1.minute) { get admin_works_path }

      expect(token).to be_present
      expect(user.reload.session_token).to eq(token)
    end
  end

  describe '操作の記録' do
    it 'ログインを記録する' do
      expect { idp_sign_in }.to change(Shinonome::OperationLog, :count).by(1)

      expect(Shinonome::OperationLog.last).to have_attributes(
        action: 'login', user_id: user.id, user_email: 'taro@example.com', remote_ip: '127.0.0.1'
      )
    end

    it '登録されていないアドレスでのログインを、断った理由とともに記録する' do
      expect { idp_sign_in(email: 'stranger@example.com') }.to change(Shinonome::OperationLog, :count).by(1)

      expect(Shinonome::OperationLog.last).to have_attributes(
        action: 'login_rejected', user_id: nil, user_email: 'stranger@example.com', detail: '管理者として登録されていない'
      )
    end

    it 'IdP が確認していないアドレスでのログインは、アドレスなしで記録する' do
      idp_sign_in(email_verified: false)

      expect(Shinonome::OperationLog.last).to have_attributes(
        action: 'login_rejected', user_id: nil, user_email: nil, detail: 'メールアドレスが確認されていない'
      )
    end

    it 'パターンに合わないアドレスでのログインを記録する' do
      Rails.configuration.x.admin_email_patterns = ['*@aozora.gr.jp']
      idp_sign_in

      expect(Shinonome::OperationLog.last).to have_attributes(
        action: 'login_rejected', user_email: 'taro@example.com', detail: '許可していないアドレス'
      )
    end

    it 'ログアウトを記録する' do
      idp_sign_in

      expect { delete admin_sign_out_path }.to change(Shinonome::OperationLog, :count).by(1)
      expect(Shinonome::OperationLog.last).to have_attributes(action: 'logout', user_id: user.id, user_email: 'taro@example.com')
    end

    it 'ログインしていないときのログアウトは記録しない' do
      expect { delete admin_sign_out_path }.not_to change(Shinonome::OperationLog, :count)
    end

    it '記録できなければ、ログアウトもしない' do
      idp_sign_in
      token = user.reload.session_token
      allow(Shinonome::OperationLog).to receive(:create!).and_raise(ActiveRecord::StatementInvalid)

      expect { delete admin_sign_out_path }.to raise_error(ActiveRecord::StatementInvalid)

      expect(user.reload.session_token).to eq(token)
      get admin_works_path
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'ログインの回数の制限' do
    # テスト環境のキャッシュは何も覚えない（null_store）ので、回数を数えるところだけ差し替える
    before do
      counter = ActiveSupport::Cache::MemoryStore.new
      allow(Admin::SessionsController.cache_store).to receive(:increment) { |*args, **options| counter.increment(*args, **options) }
    end

    it '同じ IP アドレスから 10分間に 10回を超えると、断って記録もしない' do
      expect do
        10.times { idp_sign_in(email: 'stranger@example.com') }
      end.to change(Shinonome::OperationLog, :count).by(10)

      expect { idp_sign_in(email: 'stranger@example.com') }.not_to change(Shinonome::OperationLog, :count)
      expect(response).to redirect_to(admin_sign_in_path)
      follow_redirect!
      expect(response.body).to include('ログインの回数が多すぎます')
    end

    it '制限のあいだは、登録されているアドレスでもログインできない' do
      10.times { idp_sign_in(email: 'stranger@example.com') }

      idp_sign_in
      get admin_works_path
      expect(response).to redirect_to(admin_sign_in_path)
    end

    it '10分を過ぎれば、またログインできる' do
      10.times { idp_sign_in(email: 'stranger@example.com') }

      travel 10.minutes + 1.second do
        idp_sign_in
        get admin_works_path
        expect(response).to have_http_status(:ok)
      end
    end
  end
end
