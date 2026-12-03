# frozen_string_literal: true

module Admin
  class SessionsController < ::Devise::SessionsController
    include RateLimitedCreate

    layout 'admin/session'

    # before_action :configure_sign_in_params, only: [:create]

    # GET /resource/sign_in
    # def new
    #   super
    # end

    # POST /resource/sign_in
    # def create
    #   super
    # end

    # DELETE /resource/sign_out
    #
    # session_token を更新し、控えておいた古いセッション Cookie も使えなくする
    # （Shinonome::User#authenticatable_salt を参照。全端末のセッションが無効になる）。
    # タイムアウトによる自動ログアウトはここを通らないので、放置した端末のタイムアウトで
    # 使用中の端末まで切れることはない。
    def destroy
      user = current_admin_user
      super do
        user&.rotate_session_token!
      end
    end

    # protected

    # If you have extra params to permit, append them to the sanitizer.
    # def configure_sign_in_params
    #   devise_parameter_sanitizer.permit(:sign_in, keys: [:attribute])
    # end
  end
end
