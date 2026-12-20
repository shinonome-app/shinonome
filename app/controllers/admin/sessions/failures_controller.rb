# frozen_string_literal: true

module Admin
  module Sessions
    # IdP での認証が成立しなかったとき（利用者が中止した、CSRF トークンが古い、IdP に問い合わせられない、など）に、
    # OmniAuth がここへリダイレクトしてくる。理由は OmniAuth がログに残す。
    class FailuresController < Admin::ApplicationController
      skip_before_action :authenticate_admin_user!

      # GET /admin/auth/failure?message=...
      def show
        redirect_to admin_sign_in_path, alert: '認証に失敗しました。もう一度お試しください。'
      end
    end
  end
end
