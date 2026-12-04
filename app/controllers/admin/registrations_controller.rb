# frozen_string_literal: true

module Admin
  # ログイン中の管理者自身のパスワード変更（edit/update）だけを扱う。
  # 管理者の追加・削除は管理画面の「ユーザー管理」から行うため、ルートを設けていない。
  class RegistrationsController < ::Devise::RegistrationsController
    layout 'admin/application'

    protected

    def after_update_path_for(_resource)
      admin_path
    end
  end
end
