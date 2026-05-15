# frozen_string_literal: true

module Forecast
  class SearchQuery
    def self.normalize(query)
      query.to_s.strip.gsub(/\s+/, " ")
    end
  end
end
