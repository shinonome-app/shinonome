# frozen_string_literal: true

Rails.application.routes.draw do
  get 'top/index'
  root to: 'top#index'

  # health check
  get 'up' => 'health#show'

  resources :receipts, only: %i[new create index] do
    collection do
      post 'new_add_work', to: 'receipts#new_add_work'
      post 'new_remove_work', to: 'receipts#new_remove_work'
    end
  end

  namespace :receipts do
    resources :previews, only: %i[create]
    resources :edits, only: %i[create]
    resources :thanks, only: %i[index]
  end

  resources :proofreads, only: %i[index new create]
  namespace :proofreads do
    resources :people, only: %i[index show]
    resources :previews, only: %i[create]
    resources :edits, only: %i[create]
    resources :thanks, only: %i[index]
  end

  resources :idlists, only: %i[index], path: 'idlist'
  namespace :idlists, path: 'idlist' do
    resources :workers, only: %i[index]
    resources :people, only: %i[index]
  end

  devise_for :admin_users, path: ENV.fetch('RAILS_ADMIN_PATH', nil) || 'admin', class_name: 'Shinonome::User',
                           skip: %i[registrations], controllers: {
                             passwords: 'admin/passwords',
                             sessions: 'admin/sessions'
                           }
  # 管理者の追加は管理画面の「ユーザー管理」から行うので、registrations はパスワード変更（edit/update）だけ使う
  devise_scope :admin_user do
    resource :admin_user_registration, only: %i[edit update],
                                       path: ENV.fetch('RAILS_ADMIN_PATH', nil) || 'admin',
                                       controller: 'admin/registrations'
  end

  namespace :admin, path: ENV.fetch('RAILS_ADMIN_PATH', nil) || 'admin' do
    get '/' => 'top#index'
    namespace :top do
      resources :previews, only: %i[index]
    end

    resource :top_page_content, only: %i[edit create], controller: 'top_page_contents' do
      resource :publication, only: %i[create destroy], module: :top_page_contents
      resource :preview, only: %i[create], module: :top_page_contents
      resource :tailwind_guide, only: %i[show], module: :top_page_contents
    end

    namespace :users do
      resources :others, only: %i[index create edit update destroy]
    end

    resources :news_entries

    namespace :people do
      resources :text_searches, only: %i[index]
      resources :person_index_searches, only: %i[index]
      resources :previews, only: %i[show]
    end
    resources :people do
      resources :base_people, only: %i[new create destroy]
      namespace :base_people do
        resources :text_searches, only: %i[index]
      end

      resources :person_sites, only: %i[new create destroy]
      namespace :person_sites do
        resources :text_searches, only: %i[index]
      end
    end

    namespace :works do
      resources :text_searches, only: %i[index]
      resources :work_index_searches, only: %i[index]
      resources :creator_index_searches, only: %i[index]
      resources :status_searches, only: %i[index]
      resources :unknown_creator_searches, only: %i[index]
      resources :previews, only: %i[show]
    end

    resources :works do
      resources :workfiles, only: %i[new edit create update destroy] do
        resource :download, only: %i[show], controller: 'workfiles/downloads'
      end
      resources :sites
      resources :original_books, only: %i[new edit create update destroy]
      resources :bibclasses, except: %i[show]

      resources :work_workers, only: %i[new create destroy]
      namespace :work_workers do
        resources :text_searches, only: %i[index]
        resources :worker_index_searches, only: %i[index]
      end

      resources :work_people, only: %i[new create destroy]
      namespace :work_people do
        resources :text_searches, only: %i[index]
      end

      resources :work_sites, only: %i[new create destroy]
      namespace :work_sites do
        resources :text_searches, only: %i[index]
      end
    end

    namespace :sites do
      resources :text_searches, only: %i[index]
    end
    resources :sites

    namespace :workers do
      resources :text_searches, only: %i[index]
      resources :worker_index_searches, only: %i[index]
    end
    resources :workers

    resources :admin_mail_secrets, only: %i[new create]
    namespace :admin_mail_secrets do
      resources :previews, only: %i[create]
    end

    resources :exec_commands, only: %i[index new create] do
      resource :download, only: %i[show], controller: 'exec_commands/downloads'
    end

    resources :typesettings, only: %i[index show new create destroy] do
      resources :results, only: %i[index], controller: 'typesettings/results'
      resources :sources, only: %i[index], controller: 'typesettings/sources'
    end

    resources :receipts, only: %i[index show edit update]
    namespace :receipts do
      resources :previews, only: %i[update]
      resources :bulk_removes, only: %i[create]
    end

    resources :proofreads, only: %i[index show edit update destroy] do
      member do
        get '/orders/new', to: 'proofreads/orders#new'
        post '/orders', to: 'proofreads/orders#create'
      end
    end
    namespace :proofreads do
      resources :bulk_removes, only: %i[create]
    end

    resources :work_workers, only: %i[create destroy], as: :workworkers

    resources :workfiles, only: %i[show]

    # System admin menu
    resources :sysadmin, only: %i[index]
    namespace :sysadmin do
      resources :workfile_reporters, only: %i[new]
      namespace :workfile_reporters do
        resources :searches, only: %i[index]
      end

      resources :work_reporters, only: %i[new create]
      resources :workfiles, only: %i[index show]

      resource :site_build, only: %i[show create]
    end

    # resources :work_sites
    # resources :person_sites
    # resources :work_people

    # resources :kana_types
    # resources :charsets
    # resources :file_encodings
    # resources :filetypes
    # resources :compresstypes
    # resources :roles
    # resources :worker_roles
  end

  # 送信メールを閲覧できるため開発環境のみ（認証なし）
  mount LetterOpenerWeb::Engine, at: '/letter_opener' if Rails.env.development?
end
