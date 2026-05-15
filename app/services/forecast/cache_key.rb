# frozen_string_literal: true

module Forecast
  class CacheKey
    VERSION = "v1"

    def self.build(query:, unit:)
      "forecast:#{VERSION}:#{unit}:#{query.downcase}"
    end
  end
end
