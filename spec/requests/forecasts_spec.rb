# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Forecasts", type: :request do
  before do
    Forecast::Config.rate_limit.store.clear
  end

  describe "GET /" do
    it "renders the forecast search form" do
      get "/"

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
    it "renders validation feedback for a blank query" do
      expect(Forecast::Lookup).not_to receive(:call)

      get "/forecast", params: { query: " ", unit: Forecast::Unit::CELSIUS }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Enter a postal code or address.")
    end

    it "renders a seven-day forecast for a valid query" do
      result = Forecast::Result.success(
        location: Forecast::Location.new(
          name: "Paris, Ile-de-France, France",
          latitude: 48.8535,
          longitude: 2.3484
        ),
        unit: Forecast::Unit::CELSIUS,
        daily_forecasts: [
          Forecast::DailyForecast.new(date: Date.new(2026, 5, 14), min_temperature: 11.2, max_temperature: 20.4),
          Forecast::DailyForecast.new(date: Date.new(2026, 5, 15), min_temperature: 12.0, max_temperature: 21.1),
          Forecast::DailyForecast.new(date: Date.new(2026, 5, 16), min_temperature: 10.5, max_temperature: 18.9),
          Forecast::DailyForecast.new(date: Date.new(2026, 5, 17), min_temperature: 9.8, max_temperature: 19.2),
          Forecast::DailyForecast.new(date: Date.new(2026, 5, 18), min_temperature: 13.4, max_temperature: 22.0),
          Forecast::DailyForecast.new(date: Date.new(2026, 5, 19), min_temperature: 14.1, max_temperature: 23.5),
          Forecast::DailyForecast.new(date: Date.new(2026, 5, 20), min_temperature: 13.8, max_temperature: 24.0)
        ]
      )

      allow(Forecast::Lookup).to receive(:call).with(
        query: "Paris",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::ADDRESS,
        country_code: Forecast::Country::FRANCE
      ).and_return(result)

      get "/forecast", params: { query: "Paris", unit: Forecast::Unit::CELSIUS, search_mode: Forecast::SearchMode::ADDRESS, country_code: Forecast::Country::FRANCE }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Paris, Ile-de-France, France")
      expect(response.body).to include("20.4")
      expect(response.body.scan("<tr").length).to eq(8)
    end

    it "renders an indicator when a forecast comes from cache" do
      result = Forecast::Result.success(
        location: Forecast::Location.new(
          name: "Paris, Ile-de-France, France",
          latitude: 48.8535,
          longitude: 2.3484
        ),
        unit: Forecast::Unit::CELSIUS,
        daily_forecasts: [
          Forecast::DailyForecast.new(date: Date.new(2026, 5, 14), min_temperature: 11.2, max_temperature: 20.4)
        ],
        from_cache: true
      )

      allow(Forecast::Lookup).to receive(:call).with(
        query: "Paris",
        unit: Forecast::Unit::CELSIUS,
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::UNITED_STATES
      ).and_return(result)

      get "/forecast", params: { query: "Paris", unit: Forecast::Unit::CELSIUS, search_mode: Forecast::SearchMode::POSTAL_CODE, country_code: Forecast::Country::UNITED_STATES }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Retrieved from cache")
    end

    it "renders a friendly message when no location is found" do
      allow(Forecast::Lookup).to receive(:call).and_return(Forecast::Result.no_location)

      get "/forecast", params: { query: "missing place", unit: Forecast::Unit::CELSIUS }

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include("No location found for that search.")
    end

    it "renders a friendly retry message when lookup fails" do
      allow(Forecast::Lookup).to receive(:call).and_return(Forecast::Result.external_error)

      get "/forecast", params: { query: "Paris", unit: Forecast::Unit::CELSIUS }

      expect(response).to have_http_status(:bad_gateway)
      expect(response.body).to include("Forecast is unavailable right now. Please try again.")
    end

    it "rate limits repeated lookup requests from the same client" do
      allow(Forecast::Lookup).to receive(:call).and_return(Forecast::Result.no_location)

      30.times do
        get "/forecast", params: { query: SecureRandom.uuid, unit: Forecast::Unit::CELSIUS }
        expect(response).not_to have_http_status(:too_many_requests)
      end

      get "/forecast", params: { query: "one more unique search", unit: Forecast::Unit::CELSIUS }

      expect(response).to have_http_status(:too_many_requests)
      expect(response.body).to include("Too many forecast requests. Please wait until the rate limit resets and try again.")
    end

    it "does not call the lookup service after the rate limit is exceeded" do
      allow(Forecast::Lookup).to receive(:call).and_return(Forecast::Result.no_location)

      30.times do
        get "/forecast", params: { query: SecureRandom.uuid, unit: Forecast::Unit::CELSIUS }
      end

      expect(Forecast::Lookup).not_to receive(:call)

      get "/forecast", params: { query: "blocked search", unit: Forecast::Unit::CELSIUS }
    end

    it "serves cached forecasts after the rate limit is exceeded" do
      cached_result = Forecast::Result.success(
        location: Forecast::Location.new(
          name: "Paris, Ile-de-France, France",
          latitude: 48.8535,
          longitude: 2.3484
        ),
        unit: Forecast::Unit::CELSIUS,
        daily_forecasts: [
          Forecast::DailyForecast.new(date: Date.new(2026, 5, 14), min_temperature: 11.2, max_temperature: 20.4)
        ],
        from_cache: true
      )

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
        get "/forecast", params: { query: SecureRandom.uuid, unit: Forecast::Unit::CELSIUS }
      end

      get "/forecast", params: { query: "Paris", unit: Forecast::Unit::CELSIUS, search_mode: Forecast::SearchMode::POSTAL_CODE, country_code: Forecast::Country::UNITED_STATES }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Paris, Ile-de-France, France")
      expect(response.body).to include("Retrieved from cache")
    end
  end
end
