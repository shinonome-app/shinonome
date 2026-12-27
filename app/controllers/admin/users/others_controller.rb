# frozen_string_literal: true

module Admin
  module Users
    # 管理者管理
    class OthersController < Admin::ApplicationController
      include Pagy::Backend

      before_action :set_user, only: %i[edit update destroy]

      # GET /users
      def index
        @pagy, @users = pagy(Shinonome::User.order(:id).all, limit: LIST_LIMIT)
        @user = Shinonome::User.new
      end

      # GET /users/1/edit
      def edit; end

      # POST /users
      def create
        @user = Shinonome::User.new(user_params)
        saved = Shinonome::User.transaction do
          @user.save && record_operation('user_create', detail: user_description(@user))
        end
        if saved
          redirect_to admin_users_others_path, success: '追加しました.'
        else
          @pagy, @users = pagy(Shinonome::User.order(:id).all, limit: LIST_LIMIT)
          flash.now[:alert] = '入力エラーがあります'
          render :index, status: :unprocessable_content
        end
      end

      # PATCH/PUT /users/1
      def update
        updated = Shinonome::User.transaction do
          @user.update(user_params) && record_user_update
        end
        if updated
          redirect_to admin_users_others_path, success: '更新しました.'
        else
          flash.now[:alert] = '入力エラーがあります'
          render :edit, status: :unprocessable_content
        end
      end

      # DELETE /users/1
      def destroy
        Shinonome::User.transaction do
          @user.destroy!
          record_operation('user_destroy', detail: user_description(@user))
        end
        redirect_to admin_users_others_path, success: '削除しました'
      end

      protected

      def set_user
        @user = Shinonome::User.find(params[:id])
      end

      # 操作の記録に書く、対象の管理者
      def user_description(user)
        "#{user.username} <#{user.email}>（ID: #{user.id}）"
      end

      # 変わった項目があれば、変更前と変更後を記録する
      def record_user_update
        changes = @user.saved_changes.slice('username', 'email')
        return true if changes.empty?

        detail = changes.map { |name, (before, after)| "#{name}: #{before} → #{after}" }.join('、')
        record_operation('user_update', detail: "#{detail}（ID: #{@user.id}）")
      end

      # Only allow a list of trusted parameters through.
      def user_params
        params.require(:shinonome_user).permit(:email, :username)
      end
    end
  end
end
