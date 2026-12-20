# frozen_string_literal: true

# == Schema Information
#
# Table name: users
#
#  id                     :bigint           not null, primary key
#  email                  :string           default(""), not null
#  encrypted_password     :string           default(""), not null
#  failed_attempts        :integer          default(0), not null
#  locked_at              :datetime
#  old_password           :string
#  remember_created_at    :datetime
#  reset_password_sent_at :datetime
#  reset_password_token   :string
#  session_token          :string
#  username               :string           default(""), not null
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#
# Indexes
#
#  index_users_on_email                 (email) UNIQUE
#  index_users_on_reset_password_token  (reset_password_token) UNIQUE
#  index_users_on_username              (username) UNIQUE
#

module Shinonome
  # ユーザー
  class User < ApplicationRecord
    self.table_name = :users

    EMAIL_FORMAT = /\A[^@\s]+@[^@\s]+\z/

    # ログインは外部の IdP（OpenID Connect）だけで行う（Admin::SessionsController）。
    # パスワードは使わない。email が、ログインを許可するアカウントのメールアドレスになる。
    normalizes :email, with: ->(email) { email.strip.downcase }

    validates :username, presence: true, uniqueness: { case_sensitive: false }

    # only allow letter, number, underscore and punctuation.
    validates :username, format: { with: /\A[a-zA-Z0-9_.]*\z/, multiline: true }

    validates :email, presence: true
    validates :email, format: { with: EMAIL_FORMAT }, uniqueness: { case_sensitive: false },
                      allow_blank: true, if: :will_save_change_to_email?
    validate :email_must_be_allowed, if: :will_save_change_to_email?

    # 設定されていれば、いずれかのパターンに合うアドレスだけを管理者として認める
    # （ADMIN_EMAIL_PATTERNS。本番は *@aozora.gr.jp）
    def self.allowed_email_patterns
      Rails.configuration.x.admin_email_patterns
    end

    def self.email_allowed?(email)
      patterns = allowed_email_patterns
      return true if patterns.blank?

      normalized = email.to_s.strip.downcase
      patterns.any? { |pattern| email_pattern_regexp(pattern).match?(normalized) }
    end

    # パターンの「*」は、@ を含まない任意の文字列を表す。それ以外の文字はそのまま比べる
    def self.email_pattern_regexp(pattern)
      /\A#{Regexp.escape(pattern).gsub('\*') { '[^@\s]*' }}\z/
    end
    private_class_method :email_pattern_regexp

    # ログインしてきたメールアドレスから管理者を探す。
    # 旧システムから移した行は大文字を含むかもしれないので、小文字にそろえて比べる。
    def self.find_for_login(email)
      normalized = email.to_s.strip.downcase
      return nil if normalized.empty? || !email_allowed?(normalized)

      find_by('lower(email) = ?', normalized)
    end

    # セッションに入れておき、リクエストのたびに照合する値（AdminAuthentication）。
    # ログアウト時に更新することで、それ以前に発行された Cookie を無効にする。
    def rotate_session_token!
      update_column(:session_token, SecureRandom.urlsafe_base64(32)) # rubocop:disable Rails/SkipsModelValidations
    end

    private

    def email_must_be_allowed
      return if email.blank? || self.class.email_allowed?(email)

      errors.add(:email, "は #{self.class.allowed_email_patterns.join('、')} のアドレスを指定してください")
    end
  end
end
