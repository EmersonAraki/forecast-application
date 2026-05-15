# frozen_string_literal: true

module Forecast
  class Geocoder
    def initialize(nominatim_client: ExternalApi::NominatimClient.new, via_cep_client: ExternalApi::ViaCepClient.new)
      @nominatim_client = nominatim_client
      @via_cep_client = via_cep_client
    end

    def search(query:, search_mode:, country_code:)
      direct_location = nominatim_client.search(query: query, search_mode: search_mode, country_code: country_code)
      return direct_location if direct_location.present?
      return nil unless brazilian_postal_code?(search_mode: search_mode, country_code: country_code)

      fallback_brazilian_location(query: query, country_code: country_code)
    end

    private

    attr_reader :nominatim_client, :via_cep_client

    def fallback_brazilian_location(query:, country_code:)
      address = via_cep_client.lookup(query)
      return nil if address.nil?

      address.search_queries.each do |fallback_query|
        location = nominatim_client.search(
          query: fallback_query,
          search_mode: Forecast::SearchMode::ADDRESS,
          country_code: country_code
        )

        return location if location.present?
      end

      nil
    end

    def brazilian_postal_code?(search_mode:, country_code:)
      search_mode == Forecast::SearchMode::POSTAL_CODE && country_code == Forecast::Country::BRAZIL
    end
  end
end
