# frozen_string_literal: true

module Forecast
  module Country
    UNITED_STATES = "us"
    BRAZIL = "br"
    CANADA = "ca"
    FRANCE = "fr"
    GERMANY = "de"
    UNITED_KINGDOM = "gb"
    JAPAN = "jp"
    PORTUGAL = "pt"
    SPAIN = "es"

    ALL = [
      UNITED_STATES,
      BRAZIL,
      CANADA,
      FRANCE,
      GERMANY,
      UNITED_KINGDOM,
      JAPAN,
      PORTUGAL,
      SPAIN
    ].freeze

    def self.normalize(value)
      ALL.include?(value) ? value : UNITED_STATES
    end
  end
end
