# frozen_string_literal: true

module Admin
  module TopPageContents
    # 保存した版の内容と、ほかの版との違いを見る
    class VersionsController < Admin::ApplicationController
      include TopPageContentEditing

      # base で比べる相手を選ぶ: published (公開中の内容) / previous (1 つ前に保存した版)。
      # 指定がなければ公開中の内容と比べる。この版が公開中なら、1 つ前の版と比べる。
      def show
        @version = versions.find(params[:id])
        @published = published_content
        @base_kind = base_kind
        @base = @base_kind == 'previous' ? @version.previous_version : @published
        @diff = LineDiffBuilder.new(@base&.value, @version.value).build
      end

      private

      def base_kind
        return params[:base] if %w[published previous].include?(params[:base])

        @version.currently_published? ? 'previous' : 'published'
      end
    end
  end
end
