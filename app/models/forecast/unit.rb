# frozen_string_literal: true

module Forecast
  class Unit
    CELSIUS = "celsius"
    FAHRENHEIT = "fahrenheit"
    ALL = [ CELSIUS, FAHRENHEIT ].freeze

    def self.normalize(unit)
      normalized = unit.to_s.strip.downcase
      ALL.include?(normalized) ? normalized : CELSIUS
    end
  end
end
