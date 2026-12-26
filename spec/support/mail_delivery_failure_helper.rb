# frozen_string_literal: true

# メールサーバにつながらず、AdminMailer のメールがどれも送れない状態で example を実行する。
RSpec.shared_context 'when mail delivery fails' do
  before do
    undeliverable = instance_double(ActionMailer::MessageDelivery)
    allow(undeliverable).to receive(:deliver_now).and_raise(Errno::ECONNREFUSED)
    allow(AdminMailer).to receive_messages(order_proofread: undeliverable, send_to_worker: undeliverable)
  end
end
