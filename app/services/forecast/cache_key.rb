# frozen_string_literal: true

module Forecast
  class CacheKey
    VERSION = "v1"

    def self.build(query:, unit:, search_mode:, country_code:)
      "forecast:#{VERSION}:#{country_code}:#{search_mode}:#{unit}:#{query.downcase}"
    end
  end
end
