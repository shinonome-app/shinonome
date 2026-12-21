# frozen_string_literal: true

# == Schema Information
#
# Table name: person_sites
#
#  id         :bigint           not null, primary key
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  person_id  :bigint           not null
#  site_id    :bigint           not null
#
# Indexes
#
#  index_person_sites_on_person_id              (person_id)
#  index_person_sites_on_person_id_and_site_id  (person_id,site_id) UNIQUE
#  index_person_sites_on_site_id                (site_id)
#
# Foreign Keys
#
#  fk_rails_...  (person_id => people.id)
#  fk_rails_...  (site_id => sites.id)
#

# 作者・貢献者
class PersonSite < ApplicationRecord
  belongs_to :person
  belongs_to :site

  validates :person_id, uniqueness: { scope: :site_id, message: 'がすでに関連付けられています' }
end
