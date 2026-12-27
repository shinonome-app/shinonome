# frozen_string_literal: true

require 'rails_helper'
require 'tmpdir'

RSpec.describe Admin::Sysadmin::SiteBuildsController do
  let(:user) { create(:user) }
  let(:control_dir) { Dir.mktmpdir }

  before do
    stub_const('SiteBuildRequester::CONTROL_DIR', control_dir)
    sign_in(user)
  end

  after { FileUtils.remove_entry(control_dir) }

  describe 'POST /admin/sysadmin/site_build' do
    it '再生成を要求し、誰が要求したかを記録する' do
      post admin_sysadmin_site_build_path

      expect(response).to redirect_to(admin_sysadmin_site_build_path)
      expect(SiteBuildRequester.new.pending?).to be(true)
      expect(Shinonome::OperationLog.last).to have_attributes(action: 'site_build_request', user_id: user.id, user_email: user.email)
    end

    it '記録できなければ、再生成も要求しない' do
      allow(Shinonome::OperationLog).to receive(:create!).and_raise(ActiveRecord::StatementInvalid)

      expect { post admin_sysadmin_site_build_path }.to raise_error(ActiveRecord::StatementInvalid)

      expect(SiteBuildRequester.new.pending?).to be(false)
    end

    it '要求を書き込めなかったときは記録しない' do
      allow_any_instance_of(SiteBuildRequester).to receive(:request!).and_return(false) # rubocop:disable RSpec/AnyInstance

      expect do
        post admin_sysadmin_site_build_path
      end.not_to change(Shinonome::OperationLog.where(action: 'site_build_request'), :count)
    end
  end
end
