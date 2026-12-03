# frozen_string_literal: true

# モデルの検証（Workfile::FILENAME_FORMAT）を通らない経路（update_columns や SQL コマンド）でも、
# シェルやパスとして危険なファイル名が入らないようにする。
#
# 既存データに違反する行がないことは確認済み（2026-12-03、本番 0 件）。
# もし違反する行があれば、このマイグレーションは失敗してロールバックされる。
class AddFilenameFormatCheckToWorkfiles < ActiveRecord::Migration[8.0]
  def change
    add_check_constraint :workfiles,
                         "filename IS NULL OR filename = '' OR filename ~ '^[a-zA-Z0-9][a-zA-Z0-9._-]*$'",
                         name: 'workfiles_filename_format'
  end
end
