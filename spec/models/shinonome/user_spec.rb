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

require 'rails_helper'

RSpec.describe Shinonome::User do
  describe 'validations' do
    it 'username と email があれば有効（パスワードは要らない）' do
      expect(build(:user)).to be_valid
    end

    it 'email がなければ無効' do
      user = build(:user, email: '')
      expect(user).not_to be_valid
      expect(user.errors[:email]).to be_present
    end

    it 'email の形式が正しくなければ無効' do
      expect(build(:user, email: 'not-an-address')).not_to be_valid
    end

    it '大文字と小文字だけが違う email は重複とみなす' do
      create(:user, email: 'taro@example.com')
      expect(build(:user, email: 'Taro@Example.com')).not_to be_valid
    end

    it 'email は小文字にそろえて保存する' do
      user = create(:user, email: ' Taro@Example.com ')
      expect(user.email).to eq('taro@example.com')
    end
  end

  describe '.find_for_login' do
    let!(:user) { create(:user, email: 'taro@example.com') }

    it '登録されているアドレスの管理者を返す' do
      expect(Shinonome::User.find_for_login('taro@example.com')).to eq(user)
    end

    it '大文字と小文字の違いは無視する' do
      expect(Shinonome::User.find_for_login('Taro@Example.COM')).to eq(user)
    end

    it '旧システムから移した大文字を含むアドレスにも一致する' do
      user.update_column(:email, 'Taro@Example.com') # rubocop:disable Rails/SkipsModelValidations
      expect(Shinonome::User.find_for_login('taro@example.com')).to eq(user)
    end

    it '登録されていないアドレスでは nil を返す' do
      expect(Shinonome::User.find_for_login('jiro@example.com')).to be_nil
    end

    it '一部だけが一致するアドレスでは nil を返す' do
      expect(Shinonome::User.find_for_login('taro@example.com.evil.example')).to be_nil
      expect(Shinonome::User.find_for_login('%@example.com')).to be_nil
    end

    it 'nil や空文字では nil を返す（email が空の行があっても一致させない）' do
      user.update_column(:email, '') # rubocop:disable Rails/SkipsModelValidations
      expect(Shinonome::User.find_for_login(nil)).to be_nil
      expect(Shinonome::User.find_for_login('')).to be_nil
      expect(Shinonome::User.find_for_login(' ')).to be_nil
    end
  end

  describe 'メールアドレスの制限（ADMIN_EMAIL_PATTERNS）' do
    before { Rails.configuration.x.admin_email_patterns = ['*@aozora.example'] }

    it 'パターンに合うアドレスは登録できる' do
      expect(build(:user, email: 'Taro@Aozora.Example')).to be_valid
    end

    it 'パターンに合わないアドレスは登録できない' do
      user = build(:user, email: 'taro@gmail.example')
      expect(user).not_to be_valid
      expect(user.errors[:email]).to include('は *@aozora.example のアドレスを指定してください')
    end

    it '似た名前のドメインやサブドメインは登録できない' do
      expect(build(:user, email: 'taro@notaozora.example')).not_to be_valid
      expect(build(:user, email: 'taro@sub.aozora.example')).not_to be_valid
      expect(build(:user, email: 'taro@aozora.example.evil.example')).not_to be_valid
    end

    it 'すでに登録されている、パターンに合わない管理者も、アドレス以外は更新できる' do
      user = build(:user, email: 'taro@gmail.example')
      user.save!(validate: false)

      expect(user.update(username: 'renamed')).to be(true)
    end

    it 'すでに登録されている、パターンに合わない管理者は、ログインの対象にならない' do
      build(:user, email: 'taro@gmail.example').save!(validate: false)

      expect(Shinonome::User.find_for_login('taro@gmail.example')).to be_nil
    end
  end

  describe '.email_allowed?' do
    def allowed?(email, patterns)
      Rails.configuration.x.admin_email_patterns = patterns
      Shinonome::User.email_allowed?(email)
    end

    it 'パターンがなければ、どのアドレスも通す' do
      expect(allowed?('taro@gmail.example', [])).to be(true)
    end

    it '「*」のないパターンは、そのアドレスだけを通す（大文字と小文字は区別しない）' do
      expect(allowed?('Taro@Aozora.Example', ['taro@aozora.example'])).to be(true)
      expect(allowed?('jiro@aozora.example', ['taro@aozora.example'])).to be(false)
    end

    it '「.」などの記号は、その文字としてだけ比べる' do
      expect(allowed?('taro@aozoraXexample', ['*@aozora.example'])).to be(false)
    end

    it '「*」は @ をまたがない' do
      expect(allowed?('taro@evil.example@aozora.example', ['*@aozora.example'])).to be(false)
      expect(allowed?('taro@sub.aozora.example', ['*@*.aozora.example'])).to be(true)
      expect(allowed?('taro@aozora.example', ['*@*.aozora.example'])).to be(false)
    end

    it '複数のパターンは、どれかに合えば通す' do
      patterns = ['*@aozora.example', 'taro@gmail.example']
      expect(allowed?('taro@gmail.example', patterns)).to be(true)
      expect(allowed?('jiro@gmail.example', patterns)).to be(false)
    end
  end

  describe '#rotate_session_token!' do
    it 'session_token が新しい値になる' do
      user = create(:user)
      user.rotate_session_token!
      before = user.session_token

      user.rotate_session_token!

      expect(before).to be_present
      expect(user.reload.session_token).not_to eq(before)
    end
  end
end
