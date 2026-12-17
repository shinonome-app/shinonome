# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'ActiveStorage routes' do
  it 'does not route direct uploads' do
    post '/rails/active_storage/direct_uploads', params: { blob: { filename: 'a.txt' } }, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it 'does not route disk writes' do
    put '/rails/active_storage/disk/token'
    expect(response).to have_http_status(:not_found)
  end

  it 'does not route blob downloads' do
    get '/rails/active_storage/blobs/signed-id/a.txt'
    expect(response).to have_http_status(:not_found)
  end

  it 'draws no ActiveStorage routes at all' do
    paths = Rails.application.routes.routes.map { |route| route.path.spec.to_s }
    expect(paths.grep(%r{\A/rails/active_storage})).to be_empty
  end
end
