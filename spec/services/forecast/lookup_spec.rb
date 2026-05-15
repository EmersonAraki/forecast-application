# frozen_string_literal: true

require "rails_helper"

RSpec.describe Forecast::Lookup do
  let(:location) do
    Forecast::Location.new(
      name: "Paris, Ile-de-France, France",
      latitude: 48.8535,
      longitude: 2.3484
    )
  end

  let(:daily_forecasts) do
    [
      Forecast::DailyForecast.new(date: Date.new(2026, 5, 14), min_temperature: 11.2, max_temperature: 20.4),
      Forecast::DailyForecast.new(date: Date.new(2026, 5, 15), min_temperature: 12.0, max_temperature: 21.1),
      Forecast::DailyForecast.new(date: Date.new(2026, 5, 16), min_temperature: 10.5, max_temperature: 18.9),
      Forecast::DailyForecast.new(date: Date.new(2026, 5, 17), min_temperature: 9.8, max_temperature: 19.2),
      Forecast::DailyForecast.new(date: Date.new(2026, 5, 18), min_temperature: 13.4, max_temperature: 22.0),
      Forecast::DailyForecast.new(date: Date.new(2026, 5, 19), min_temperature: 14.1, max_temperature: 23.5),
      Forecast::DailyForecast.new(date: Date.new(2026, 5, 20), min_temperature: 13.8, max_temperature: 24.0)
    ].freeze
  end

  let(:geocoder) { instance_double(ExternalApi::NominatimClient, search: location) }
  let(:weather_client) { instance_double(ExternalApi::OpenMeteoClient, forecast: daily_forecasts) }
  let(:cache) { ActiveSupport::Cache::MemoryStore.new }

  describe ".normalize_query" do
    it "strips and collapses whitespace" do
      expect(described_class.normalize_query("  10001   New   York  ")).to eq("10001 New York")
    end
  end

  describe ".normalize_unit" do
    it "defaults blank units to celsius" do
      expect(described_class.normalize_unit(nil)).to eq(Forecast::Unit::CELSIUS)
      expect(described_class.normalize_unit("")).to eq(Forecast::Unit::CELSIUS)
    end

    it "supports fahrenheit" do
      expect(described_class.normalize_unit(Forecast::Unit::FAHRENHEIT)).to eq(Forecast::Unit::FAHRENHEIT)
    end

    it "falls back to celsius for unsupported units" do
      expect(described_class.normalize_unit("kelvin")).to eq(Forecast::Unit::CELSIUS)
    end
  end

  describe ".normalize_search_mode" do
    it "defaults blank modes to postal code" do
      expect(described_class.normalize_search_mode(nil)).to eq(Forecast::SearchMode::POSTAL_CODE)
      expect(described_class.normalize_search_mode("")).to eq(Forecast::SearchMode::POSTAL_CODE)
    end

    it "supports address search" do
      expect(described_class.normalize_search_mode(Forecast::SearchMode::ADDRESS)).to eq(Forecast::SearchMode::ADDRESS)
    end
  end

  describe ".normalize_country_code" do
    it "defaults blank countries to the United States" do
      expect(described_class.normalize_country_code(nil)).to eq(Forecast::Country::UNITED_STATES)
      expect(described_class.normalize_country_code("")).to eq(Forecast::Country::UNITED_STATES)
    end

    it "supports explicit countries" do
      expect(described_class.normalize_country_code(Forecast::Country::GERMANY)).to eq(Forecast::Country::GERMANY)
    end
  end

  describe ".cached?" do
    it "returns true when a normalized query and unit are already cached" do
      described_class.call(
        query: " Paris ",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::UNITED_STATES,
        geocoder: geocoder,
        weather_client: weather_client,
        cache: cache
      )

      expect(
        described_class.cached?(
          query: "paris",
          unit: Forecast::Unit::CELSIUS,
          search_mode: Forecast::SearchMode::POSTAL_CODE,
          country_code: Forecast::Country::UNITED_STATES,
          cache: cache
        )
      ).to eq(true)
    end

    it "returns false for cache misses and blank queries" do
      expect(
        described_class.cached?(
          query: "Paris",
          unit: Forecast::Unit::CELSIUS,
          search_mode: Forecast::SearchMode::POSTAL_CODE,
          country_code: Forecast::Country::UNITED_STATES,
          cache: cache
        )
      ).to eq(false)
      expect(
        described_class.cached?(
          query: " ",
          unit: Forecast::Unit::CELSIUS,
          search_mode: Forecast::SearchMode::POSTAL_CODE,
          country_code: Forecast::Country::UNITED_STATES,
          cache: cache
        )
      ).to eq(false)
    end
  end

  describe ".call" do
    it "returns validation failure for blank query without calling clients" do
      result = described_class.call(
        query: " ",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::UNITED_STATES,
        geocoder: geocoder,
        weather_client: weather_client,
        cache: cache
      )

      expect(result).to be_validation_error
      expect(geocoder).not_to have_received(:search)
      expect(weather_client).not_to have_received(:forecast)
    end

    it "returns a successful forecast result" do
      result = described_class.call(
        query: " Paris ",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::ADDRESS,
        country_code: Forecast::Country::FRANCE,
        geocoder: geocoder,
        weather_client: weather_client,
        cache: cache
      )

      expect(result).to be_success
      expect(result.location.name).to eq("Paris, Ile-de-France, France")
      expect(result.daily_forecasts.length).to eq(7)
      expect(result.unit).to eq(Forecast::Unit::CELSIUS)
      expect(result).not_to be_from_cache
      expect(geocoder).to have_received(:search).with(query: "Paris", search_mode: Forecast::SearchMode::ADDRESS, country_code: Forecast::Country::FRANCE)
      expect(weather_client).to have_received(:forecast).with(latitude: 48.8535, longitude: 2.3484, unit: Forecast::Unit::CELSIUS)
    end

    it "caches successful results for repeated normalized query and unit requests" do
      2.times do
        described_class.call(
          query: "  Paris  ",
          unit: Forecast::Unit::CELSIUS,
          search_mode: Forecast::SearchMode::POSTAL_CODE,
          country_code: Forecast::Country::UNITED_STATES,
          geocoder: geocoder,
          weather_client: weather_client,
          cache: cache
        )
      end

      expect(geocoder).to have_received(:search).once
      expect(weather_client).to have_received(:forecast).once
    end

    it "marks results returned from cache" do
      first_result = described_class.call(
        query: "Paris",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::UNITED_STATES,
        geocoder: geocoder,
        weather_client: weather_client,
        cache: cache
      )
      second_result = described_class.call(
        query: "Paris",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::UNITED_STATES,
        geocoder: geocoder,
        weather_client: weather_client,
        cache: cache
      )

      expect(first_result).not_to be_from_cache
      expect(second_result).to be_from_cache
    end

    it "uses separate cache keys for celsius and fahrenheit" do
      described_class.call(query: "Paris", unit: Forecast::Unit::CELSIUS, search_mode: Forecast::SearchMode::POSTAL_CODE, country_code: Forecast::Country::UNITED_STATES, geocoder: geocoder, weather_client: weather_client, cache: cache)
      described_class.call(query: "Paris", unit: Forecast::Unit::FAHRENHEIT, search_mode: Forecast::SearchMode::POSTAL_CODE, country_code: Forecast::Country::UNITED_STATES, geocoder: geocoder, weather_client: weather_client, cache: cache)

      expect(weather_client).to have_received(:forecast).with(latitude: 48.8535, longitude: 2.3484, unit: Forecast::Unit::CELSIUS).once
      expect(weather_client).to have_received(:forecast).with(latitude: 48.8535, longitude: 2.3484, unit: Forecast::Unit::FAHRENHEIT).once
    end

    it "does not cache no-location failures" do
      no_match_geocoder = instance_double(ExternalApi::NominatimClient, search: nil)

      2.times do
        result = described_class.call(
          query: "missing place",
          unit: Forecast::Unit::CELSIUS,
          search_mode: Forecast::SearchMode::POSTAL_CODE,
          country_code: Forecast::Country::UNITED_STATES,
          geocoder: no_match_geocoder,
          weather_client: weather_client,
          cache: cache
        )

        expect(result).to be_no_location
      end

      expect(no_match_geocoder).to have_received(:search).twice
      expect(weather_client).not_to have_received(:forecast)
    end

    it "does not cache external API failures" do
      failing_weather_client = instance_double(ExternalApi::OpenMeteoClient)
      allow(failing_weather_client).to receive(:forecast).and_raise(ExternalApi::OpenMeteoClient::Error, "bad response")

      2.times do
        result = described_class.call(
          query: "Paris",
          unit: Forecast::Unit::CELSIUS,
          search_mode: Forecast::SearchMode::POSTAL_CODE,
          country_code: Forecast::Country::UNITED_STATES,
          geocoder: geocoder,
          weather_client: failing_weather_client,
          cache: cache
        )

        expect(result).to be_external_error
      end

      expect(failing_weather_client).to have_received(:forecast).twice
    end
  end
end
