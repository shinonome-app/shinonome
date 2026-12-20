# frozen_string_literal: true

require 'rails_helper'

# RateLimitedCreate を include したコントローラの create は、IP ごとに 10 分間で 10 回まで
RSpec.describe 'Rate limits' do
  describe 'POST admin sign in' do
    let(:params) { { admin_user: { login: 'nobody', password: 'wrong' } } }

    it 'returns 429 after 10 attempts' do
      10.times do
        post admin_user_session_path, params: params
        expect(response).not_to have_http_status(:too_many_requests)
      end

      post admin_user_session_path, params: params
      expect(response).to have_http_status(:too_many_requests)
      expect(response.body).to include('10分ほど待ってから')
    end
  end

  describe 'POST admin password reset' do
    let(:params) { { admin_user: { email: 'nobody@example.com' } } }

    it 'returns 429 after 10 requests' do
      10.times { post admin_user_password_path, params: params }

      post admin_user_password_path, params: params
      expect(response).to have_http_status(:too_many_requests)
    end
  end
end
