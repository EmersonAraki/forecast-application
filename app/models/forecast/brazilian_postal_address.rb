# frozen_string_literal: true

module Forecast
  class BrazilianPostalAddress
    attr_reader :street, :neighborhood, :city, :state

    def initialize(street:, neighborhood:, city:, state:)
      @street = street
      @neighborhood = neighborhood
      @city = city
      @state = state
    end

    def search_queries
      [
        [ street, neighborhood, city, state, "Brasil" ],
        [ neighborhood, city, state, "Brasil" ],
        [ city, state, "Brasil" ]
      ].map { |parts| parts.compact_blank.join(", ") }.uniq.freeze
    end
  end
end
