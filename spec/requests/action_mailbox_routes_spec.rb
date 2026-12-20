# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Action Mailbox routes' do
  it 'does not route inbound email ingresses' do
    post '/rails/action_mailbox/relay/inbound_emails'
    expect(response).to have_http_status(:not_found)
  end

  it 'draws no Action Mailbox routes at all' do
    paths = Rails.application.routes.routes.map { |route| route.path.spec.to_s }
    expect(paths.grep(%r{\A/rails/(action_mailbox|conductor)})).to be_empty
  end
end
