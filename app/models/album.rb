class Album < ApplicationRecord
  include Userable

  validates :name, presence: true
end
