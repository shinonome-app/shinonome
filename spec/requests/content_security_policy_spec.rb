# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Content Security Policy' do
  let(:user) { create(:user) }

  it 'enforces the policy on admin pages' do
    sign_in(user)
    get '/admin'

    policy = response.headers['Content-Security-Policy']
    expect(policy).to include("default-src 'self'")
    expect(policy).to include("object-src 'none'")
    expect(policy).to include("frame-ancestors 'none'")
    expect(response.headers['Content-Security-Policy-Report-Only']).to be_nil
  end

  it 'adds the nonce to the importmap inline script' do
    sign_in(user)
    get '/admin'

    nonce = response.headers['Content-Security-Policy'][/'nonce-([^']+)'/, 1]
    expect(nonce).to be_present
    expect(response.body).to include(%(<script type="importmap" data-turbo-track="reload" nonce="#{nonce}">))
  end

  it 'uses a random nonce even before a session exists, and a new one per request' do
    nonces = Array.new(2) do
      get new_receipt_path
      response.headers['Content-Security-Policy'][/'nonce-([^']*)'/, 1]
    end

    expect(nonces).to all(be_present)
    expect(nonces.uniq.size).to eq(2)
  end

  it 'enforces the policy on public pages' do
    get new_receipt_path

    expect(response.headers['Content-Security-Policy']).to include("default-src 'self'")
  end

  it 'keeps only the sandbox policy on previews' do
    sign_in(user)
    get '/admin/top/previews'

    expect(response.headers['Content-Security-Policy']).to start_with('sandbox')
    expect(response.headers['Content-Security-Policy-Report-Only']).to be_nil
  end
end
