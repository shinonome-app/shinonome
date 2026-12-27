# frozen_string_literal: true

source 'https://rubygems.org'
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

ruby '3.4.13'

# Rails は、使うフレームワークだけを入れる（config/application.rb で読み込むものと対応する）。
# gem 'rails' は Action Cable、Action Mailbox、Action Text も入れるので使わない。
rails_version = '8.1.4.1'

gem 'actionmailer', rails_version
gem 'actionpack', rails_version
gem 'actionview', rails_version
gem 'activejob', rails_version
gem 'activemodel', rails_version
gem 'activerecord', rails_version
gem 'activestorage', rails_version
gem 'activesupport', rails_version
gem 'railties', rails_version

# The original asset pipeline for Rails [https://github.com/rails/sprockets-rails]
# gem 'sprockets-rails'

# Use Puma as the app server
gem 'puma', '~> 8.2'

# Bundle and transpile JavaScript [https://github.com/rails/jsbundling-rails]
# gem 'jsbundling-rails'

# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem 'turbo-rails'

# Use Active Model has_secure_password
# gem 'bcrypt', '~> 3.1.7'

# Use Active Storage variant
# gem 'image_processing', '~> 1.2'

# Reduces boot times through caching; required in config/boot.rb
gem 'bootsnap', '>= 1.4.4', require: false

# Use PostgreSQL instead of Sqlite3
gem 'pg'

# Use I18n
gem 'rails-i18n'

# Component system for Rails
gem 'view_component'

# 管理画面のログイン（OpenID Connect）
gem 'omniauth_openid_connect'

# Pagination in views
gem 'pagy', '~> 9.0'

# Use importmap and TailswindCSS
gem 'importmap-rails'
gem 'propshaft'
gem 'tailwindcss-rails'

# Some libraries use rexml as XML processor
gem 'rexml'

# Makes dummy data for seeds
gem 'faker'
gem 'gimei'

# gem 'lograge'
# gem 'lograge-sql'

gem 'skylight'

gem 'csv'
gem 'nkf'

# ZIP read/write (Workfile, CsvCreator etc.)
# 3.4+ prevents extracting entries outside the destination directory
gem 'rubyzip', '>= 3.4'

# Line diff of two versions of a text (the editor of the top page)
gem 'diff-lcs'

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem 'debug', platforms: %i[mri mingw x64_mingw]

  # Annotate models with DB
  gem 'annotaterb', require: false

  # Ruby static analytics and lint
  gem 'rubocop'
  gem 'rubocop-capybara', require: false
  gem 'rubocop-factory_bot', require: false
  gem 'rubocop-rails', require: false
  gem 'rubocop-rspec', require: false
  gem 'rubocop-rspec_rails', require: false

  gem 'dotenv-rails'

  gem 'brakeman'
  gem 'bundler-audit', require: false
end

group :development do
  # Access an interactive console on exception pages or by calling 'console' anywhere in the code.
  gem 'web-console', '>= 4.1.0'
  # Display performance information such as SQL time and flame graphs for each request in your browser.
  # Can be configured to work on production as well see: https://github.com/MiniProfiler/rack-mini-profiler/blob/master/README.md
  gem 'listen', '~> 3.3'
  gem 'rack-mini-profiler'

  # Fake mail system on web
  gem 'letter_opener_web'
end

group :test do
  # Adds support for Capybara system testing and selenium driver
  gem 'capybara', '>= 3.26'
  gem 'selenium-webdriver'
  # Easy installation and use of web drivers to run system tests with browsers
  # gem 'webdrivers'
  gem 'selenium-devtools'

  # Use Rspec instead of MiniTest
  gem 'rspec-rails'

  # Retry for flaky tests
  gem 'rspec-retry'

  # Support tools with Rspec
  gem 'factory_bot_rails'
  gem 'test-prof'
end

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem 'tzinfo-data', platforms: %i[mingw mswin x64_mingw jruby]

gem 'erb_lint', '> 0.3.0', require: false

gem 'kamal', require: false

gem 'aozora2html', '~> 3.0'

gem 'lexer_kit', '~> 0.6'
gem 'natsuzora', '~> 0.4'
