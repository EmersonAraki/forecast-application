# frozen_string_literal: true

require "rails_helper"

RSpec.describe Forecast::Geocoder do
  describe "#search" do
    it "falls back through ViaCEP for Brazilian postal codes missing from Nominatim" do
      location = Forecast::Location.new(
        name: "Suzano, São Paulo, Região Sudeste, Brasil",
        latitude: -23.5427842,
        longitude: -46.3108391
      )
      postal_address = Forecast::BrazilianPostalAddress.new(
        street: "Rua Pedro José Papaiz",
        neighborhood: "Jardim Santa Helena",
        city: "Suzano",
        state: "SP"
      )
      nominatim_client = instance_double(ExternalApi::NominatimClient)
      via_cep_client = instance_double(ExternalApi::ViaCepClient, lookup: postal_address)

      allow(nominatim_client).to receive(:search).with(
        query: "08674290",
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::BRAZIL
      ).and_return(nil)
      allow(nominatim_client).to receive(:search).with(
        query: "Rua Pedro José Papaiz, Jardim Santa Helena, Suzano, SP, Brasil",
        search_mode: Forecast::SearchMode::ADDRESS,
        country_code: Forecast::Country::BRAZIL
      ).and_return(nil)
      allow(nominatim_client).to receive(:search).with(
        query: "Jardim Santa Helena, Suzano, SP, Brasil",
        search_mode: Forecast::SearchMode::ADDRESS,
        country_code: Forecast::Country::BRAZIL
      ).and_return(nil)
      allow(nominatim_client).to receive(:search).with(
        query: "Suzano, SP, Brasil",
        search_mode: Forecast::SearchMode::ADDRESS,
        country_code: Forecast::Country::BRAZIL
      ).and_return(location)

      result = described_class.new(nominatim_client: nominatim_client, via_cep_client: via_cep_client).search(
        query: "08674290",
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::BRAZIL
      )

      expect(result).to eq(location)
      expect(via_cep_client).to have_received(:lookup).with("08674290")
    end

    it "does not call ViaCEP outside Brazil postal code searches" do
      location = Forecast::Location.new(name: "New York, United States", latitude: 40.7128, longitude: -74.006)
      nominatim_client = instance_double(ExternalApi::NominatimClient, search: location)
      via_cep_client = instance_double(ExternalApi::ViaCepClient)
      allow(via_cep_client).to receive(:lookup)

      result = described_class.new(nominatim_client: nominatim_client, via_cep_client: via_cep_client).search(
        query: "10001",
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::UNITED_STATES
      )

      expect(result).to eq(location)
      expect(via_cep_client).not_to have_received(:lookup)
    end
  end
end
