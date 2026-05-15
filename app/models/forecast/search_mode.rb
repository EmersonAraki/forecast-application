# frozen_string_literal: true

module Forecast
  module SearchMode
    POSTAL_CODE = "postal_code"
    ADDRESS = "address"
    ALL = [ POSTAL_CODE, ADDRESS ].freeze

    def self.normalize(value)
      ALL.include?(value) ? value : POSTAL_CODE
    end
  end
end
