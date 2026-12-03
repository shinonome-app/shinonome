# frozen_string_literal: true

require 'digest/md5'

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

    # Include default devise modules. Others available are:
    # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
    devise :database_authenticatable, :registerable,
           :recoverable, :rememberable, :validatable,
           :lockable, :timeoutable,
           authentication_keys: [:login]

    validates :username, presence: true, uniqueness: { case_sensitive: false }

    # only allow letter, number, underscore and punctuation.
    validates :username, format: { with: /\A[a-zA-Z0-9_.]*\z/, multiline: true }

    attr_writer :login

    def login
      @login || username || email
    end

    def self.find_for_database_authentication(warden_conditions)
      conditions = warden_conditions.dup
      login = conditions.delete(:login)
      if login
        where(conditions.to_h).find_by('lower(username) = :value OR lower(email) = :value',
                                       { value: login.downcase })
      elsif conditions.key?(:username) || conditions.key?(:email)
        find_by(conditions.to_h)
      end
    end

    def valid_password?(password)
      return true if super

      return false if old_password.blank?
      return false unless Devise.secure_compare(old_password, Digest::MD5.hexdigest(password.to_s))

      migrate_legacy_password!(password)
      true
    end

    # Devise はセッション（と remember me の Cookie）にこの値を入れ、リクエストのたびに照合する。
    # session_token を含めておき、ログアウト時に更新することで、それ以前に発行された Cookie を無効にする
    # （どの端末でログアウトしても、全端末のセッションが無効になる）。
    def authenticatable_salt
      "#{super}#{session_token}"
    end

    def rotate_session_token!
      update_column(:session_token, SecureRandom.urlsafe_base64(32)) # rubocop:disable Rails/SkipsModelValidations
    end

    private

    def migrate_legacy_password!(password)
      update_columns( # rubocop:disable Rails/SkipsModelValidations
        encrypted_password: Devise::Encryptor.digest(self.class, password),
        old_password: nil
      )
    end
  end
end
