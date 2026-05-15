# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Forecasts", type: :request do
  before do
    Forecast::Config.rate_limit.store.clear
  end

  describe "GET /" do
    it "renders the forecast search form", :aggregate_failures do
      get root_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Forecast")
      expect(response.body).to include("Postal code or address")
      expect(response.body).to include("Postal / zip code")
      expect(response.body).to include("United States")
      expect(response.body).to include("Celsius")
      expect(response.body).to include("Fahrenheit")
    end
  end

  describe "GET /forecast" do
    it "renders validation feedback for a blank query", :aggregate_failures do
      expect(Forecast::Lookup).not_to receive(:call)

      get forecast_path, params: { query: " ", unit: Forecast::Unit::CELSIUS }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Enter a postal code or address.")
    end

    it "renders a seven-day forecast for a valid query", :aggregate_failures do
      result = build(:forecast_result)

      allow(Forecast::Lookup).to receive(:call).with(
        query: "Paris",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::ADDRESS,
        country_code: Forecast::Country::FRANCE
      ).and_return(result)

      get forecast_path, params: { query: "Paris", unit: Forecast::Unit::CELSIUS, search_mode: Forecast::SearchMode::ADDRESS, country_code: Forecast::Country::FRANCE }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Paris, Ile-de-France, France")
      expect(response.body).to include("20.4")
      expect(response.body.scan("<tr").length).to eq(8)
    end

    it "renders an indicator when a forecast comes from cache", :aggregate_failures do
      result = build(:forecast_result, daily_forecast_count: 1, from_cache: true)

      allow(Forecast::Lookup).to receive(:call).with(
        query: "Paris",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::UNITED_STATES
      ).and_return(result)

      get forecast_path, params: { query: "Paris", unit: Forecast::Unit::CELSIUS, search_mode: Forecast::SearchMode::POSTAL_CODE, country_code: Forecast::Country::UNITED_STATES }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Retrieved from cache")
    end

    it "renders a friendly message when no location is found", :aggregate_failures do
      allow(Forecast::Lookup).to receive(:call).and_return(Forecast::Result.no_location)

      get forecast_path, params: { query: "missing place", unit: Forecast::Unit::CELSIUS }

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("No location found for that search.")
    end

    it "renders a friendly retry message when lookup fails", :aggregate_failures do
      allow(Forecast::Lookup).to receive(:call).and_return(Forecast::Result.external_error)

      get forecast_path, params: { query: "Paris", unit: Forecast::Unit::CELSIUS }

      expect(response).to have_http_status(:bad_gateway)
      expect(response.body).to include("Forecast is unavailable right now. Please try again.")
    end

    it "rate limits repeated lookup requests from the same client", :aggregate_failures do
      allow(Forecast::Lookup).to receive(:call).and_return(Forecast::Result.no_location)

      30.times do
        get forecast_path, params: { query: SecureRandom.uuid, unit: Forecast::Unit::CELSIUS }
        expect(response).not_to have_http_status(:too_many_requests)
      end

      get forecast_path, params: { query: "one more unique search", unit: Forecast::Unit::CELSIUS }

      expect(response).to have_http_status(:too_many_requests)
      expect(response.body).to include("Too many forecast requests. Please wait until the rate limit resets and try again.")
    end

    it "does not call the lookup service after the rate limit is exceeded" do
      allow(Forecast::Lookup).to receive(:call).and_return(Forecast::Result.no_location)

      30.times do
        get forecast_path, params: { query: SecureRandom.uuid, unit: Forecast::Unit::CELSIUS }
      end

      expect(Forecast::Lookup).not_to receive(:call)

      get forecast_path, params: { query: "blocked search", unit: Forecast::Unit::CELSIUS }
    end

    it "serves cached forecasts after the rate limit is exceeded", :aggregate_failures do
      cached_result = build(:forecast_result, daily_forecast_count: 1, from_cache: true)

      allow(Forecast::Lookup).to receive(:call).and_return(Forecast::Result.no_location)
      allow(Forecast::Lookup).to receive(:call).with(
        query: "Paris",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::UNITED_STATES
      ).and_return(cached_result)
      allow(Forecast::Lookup).to receive(:cached?).and_return(false)
      allow(Forecast::Lookup).to receive(:cached?).with(
        query: "Paris",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::UNITED_STATES
      ).and_return(true)

      30.times do
        get forecast_path, params: { query: SecureRandom.uuid, unit: Forecast::Unit::CELSIUS }
      end

      get forecast_path, params: { query: "Paris", unit: Forecast::Unit::CELSIUS, search_mode: Forecast::SearchMode::POSTAL_CODE, country_code: Forecast::Country::UNITED_STATES }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Paris, Ile-de-France, France")
      expect(response.body).to include("Retrieved from cache")
    end
  end
end
