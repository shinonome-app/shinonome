# frozen_string_literal: true

# 管理者のログイン状態を扱う。
#
# セッションには、管理者の ID、その時点の session_token、ログインした時刻、最後に操作した時刻を入れる。
# - session_token はリクエストのたびに DB の値と照合する。ログアウト時に更新するので、
#   それ以前に発行された Cookie は使えなくなる（どの端末でログアウトしても、全端末のセッションが無効になる）。
# - 最後の操作から SESSION_TIMEOUT を過ぎると、ログアウトした扱いにする。
#   タイムアウトでは session_token を更新しないので、放置した端末のタイムアウトで使用中の端末まで切れることはない。
# - ログインから SESSION_MAX_AGE を過ぎたときも、操作を続けていたかどうかに関係なく、ログアウトした扱いにする。
#   盗まれた Cookie が、アクセスを続けるかぎり使われ続けることを防ぐ。ログインし直すには IdP のセッションが要る。
module AdminAuthentication
  extend ActiveSupport::Concern

  SESSION_TIMEOUT = 12.hours
  SESSION_MAX_AGE = 7.days

  included do
    before_action :authenticate_admin_user!
    helper_method :current_admin_user
  end

  private

  def current_admin_user
    return @current_admin_user if defined?(@current_admin_user)

    @current_admin_user = admin_user_from_session
  end

  def authenticate_admin_user!
    if current_admin_user
      session[:admin_last_seen_at] = Time.current.to_i
      return
    end

    message = admin_session_expiry_message
    forget_admin_session
    store_admin_return_to
    flash[:alert] = message if message
    redirect_to admin_sign_in_path
  end

  # ログインさせる。ログイン前に開こうとしたページがあれば、そのパスを返す。
  def sign_in_admin(user)
    return_to = session[:admin_return_to]
    reset_session # ログインの前後でセッションを作り直す

    user.rotate_session_token! if user.session_token.blank?
    session[:admin_user_id] = user.id
    session[:admin_session_token] = user.session_token
    session[:admin_signed_in_at] = Time.current.to_i
    session[:admin_last_seen_at] = Time.current.to_i
    @current_admin_user = user

    return_to
  end

  def sign_out_admin
    current_admin_user&.rotate_session_token!
    reset_session
    @current_admin_user = nil
  end

  def admin_user_from_session
    return nil if session[:admin_user_id].blank? || admin_session_timed_out? || admin_session_too_old?

    user = Shinonome::User.find_by(id: session[:admin_user_id])
    return nil if user.nil? || user.session_token.blank?
    return nil unless ActiveSupport::SecurityUtils.secure_compare(user.session_token, session[:admin_session_token].to_s)

    user
  end

  def admin_session_timed_out?
    session[:admin_user_id].present? && session[:admin_last_seen_at].to_i <= SESSION_TIMEOUT.ago.to_i
  end

  def admin_session_too_old?
    session[:admin_user_id].present? && session[:admin_signed_in_at].to_i <= SESSION_MAX_AGE.ago.to_i
  end

  def admin_session_expiry_message
    if admin_session_timed_out?
      'セッションがタイムアウトしました。もう一度ログインしてください。'
    elsif admin_session_too_old?
      'ログインから一定の期間が過ぎたため、ログアウトしました。もう一度ログインしてください。'
    end
  end

  def forget_admin_session
    session.delete(:admin_user_id)
    session.delete(:admin_session_token)
    session.delete(:admin_signed_in_at)
    session.delete(:admin_last_seen_at)
  end

  # ログイン後に戻れるように、開こうとしたページを覚えておく（画面を開く GET だけ）
  def store_admin_return_to
    return unless request.get? && !request.xhr?

    path = request.fullpath
    # 「//example.com」のような形は、リダイレクト先として別のホストと解釈されるので覚えない
    session[:admin_return_to] = path if path.start_with?('/') && !path.start_with?('//')
  end
end
