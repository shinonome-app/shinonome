# frozen_string_literal: true

module Admin
  module Typesettings
    class ResultsController < Admin::ApplicationController
      # 変換結果の HTML には外部から届いたテキストの内容が含まれ、エスケープされない部分もある。
      # 管理画面と同じオリジンで動かさないよう、CSP の sandbox で opaque origin にしてスクリプトも止める
      # （結果の表示にスクリプトは不要。CSS は sandbox 下でも読み込まれる）。
      SANDBOX_POLICY = 'sandbox'

      before_action :set_sandbox_policy

      # GET /admin/typesettings/1/results
      def index
        @typesetting = Typesetting.find(params[:typesetting_id])

        content = File.read(@typesetting.file_path, encoding: 'Shift_JIS:Shift_JIS')

        content.gsub!('../../aozora.css', '/css/aozora.css')

        render body: content, layout: false, content_type: 'text/html;charset=Shift_JIS'
      rescue Errno::ENOENT
        redirect_to admin_typesettings_path, alert: '変換結果のファイルが見つかりません'
      end

      private

      def set_sandbox_policy
        response.headers['Content-Security-Policy'] = SANDBOX_POLICY
      end
    end
  end
end
