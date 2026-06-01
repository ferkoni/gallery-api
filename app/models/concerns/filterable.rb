module Filterable
  extend ActiveSupport::Concern

  included do
    def self.from_date(date)
      where("created_at >= ?", date)
    end
  end
end
