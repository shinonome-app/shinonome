# frozen_string_literal: true

module Admin
  # 管理者のログインとログアウト。
  #
  # 本人の確認は外部の IdP（OpenID Connect）に任せる（config/initializers/omniauth.rb）。
  # ログインできるのは、IdP が確認済みとして返したメールアドレスが
  # Shinonome::User（「管理者の追加・削除」で管理）に登録されている場合だけ。
  # ADMIN_EMAIL_PATTERNS が設定されていれば、さらにそのパターンに合うアドレスに限る。
  # どの IdP かによって扱いを変えることはしない。
  class SessionsController < Admin::ApplicationController
    skip_before_action :authenticate_admin_user!

    layout 'admin/session'

    # 操作の記録に残す、ログインさせない理由
    REJECTION_DETAILS = {
      unverified: 'メールアドレスが確認されていない',
      not_allowed: '許可していないアドレス',
      not_registered: '管理者として登録されていない'
    }.freeze

    # ログインボタンは /admin/auth/oidc へ POST し、そこから IdP へリダイレクトされる。
    # フォームの送信先はリダイレクト先まで form-action で検査され、IdP がさらに別のオリジンへ
    # リダイレクトすることもあるので、この画面だけは送信先を HTTPS のサイト全般に広げる。
    # この画面にあるフォームはログインボタンだけで、利用者が入力した内容は表示しない。
    content_security_policy only: :new do |policy|
      # 開発環境では、手元で動かしている IdP（http://localhost）も使えるようにする
      policy.form_action :self, 'https:', *('http:' if Rails.env.development?)
    end

    # GET /admin/sign_in
    def new
      redirect_to admin_path if current_admin_user
    end

    # GET /admin/auth/:provider/callback
    #
    # IdP から戻ってきたリクエストを OmniAuth が検証し、結果を omniauth.auth に入れて渡してくる。
    def create
      auth = request.env['omniauth.auth']
      # OmniAuth を通っていないリクエスト（有効にしていないプロバイダのパスを直接開いた、など）
      return head :not_found if auth.nil?

      email = login_email(auth)
      reason = rejection_reason(email)
      return reject(email, reason) if reason

      return_to = sign_in_admin(Shinonome::User.find_for_login(email))
      record_operation('login')
      redirect_to return_to || admin_path
    end

    # DELETE /admin/sign_out
    def destroy
      user = current_admin_user
      sign_out_admin
      record_operation('logout', user:) if user
      redirect_to admin_sign_in_path, status: :see_other
    end

    private

    # IdP が確認済みとして返したメールアドレス。なければ nil
    def login_email(auth)
      if auth.provider.to_s == 'developer'
        # 入力されたメールアドレスをそのまま信用するので、development 以外では受け付けない
        auth.info.email if Rails.env.development?
      elsif [true, 'true'].include?(auth.info.email_verified)
        # 未確認のアドレスは、本人のものとは限らないので使わない。
        # email_verified を文字列で返す IdP もある
        auth.info.email
      end
    end

    # ログインさせない理由。ログインできるなら nil
    def rejection_reason(email)
      if email.blank?
        :unverified
      elsif !Shinonome::User.email_allowed?(email)
        :not_allowed
      elsif Shinonome::User.find_for_login(email).nil?
        :not_registered
      end
    end

    def rejection_message(reason, email)
      case reason
      when :unverified
        'このアカウントのメールアドレスは確認されていないため、ログインできません。'
      when :not_allowed
        "#{email} ではログインできません。#{Shinonome::User.allowed_email_patterns.join('、')} のアドレスのアカウントでログインしてください。"
      when :not_registered
        "#{email} は管理者として登録されていません。別のアカウントでログインするか、ほかの管理者に登録を依頼してください。"
      end
    end

    def reject(email, reason)
      logger.warn "Admin login rejected: #{email.presence || '(no verified email)'}"
      record_operation('login_rejected', detail: REJECTION_DETAILS.fetch(reason), user: nil, email:)
      redirect_to admin_sign_in_path, alert: rejection_message(reason, email)
    end
  end
end
