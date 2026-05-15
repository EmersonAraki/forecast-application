# frozen_string_literal: true

require "cgi"
require "rails_helper"

RSpec.describe ExternalApi::OpenMeteoClient do
  describe "#forecast" do
    it "requests seven daily min and max temperature forecasts", :aggregate_failures do
      response = instance_double(Net::HTTPResponse, code: "200", body: <<~JSON)
        {
          "current": { "temperature_2m": 18.5 },
          "daily": {
            "time": ["2026-05-14", "2026-05-15", "2026-05-16", "2026-05-17", "2026-05-18", "2026-05-19", "2026-05-20"],
            "temperature_2m_min": [11.2, 12.0, 10.5, 9.8, 13.4, 14.1, 13.8],
            "temperature_2m_max": [20.4, 21.1, 18.9, 19.2, 22.0, 23.5, 24.0]
          }
        }
      JSON
      captured_request = nil

      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        expect(use_ssl).to eq(true)
        expect(open_timeout).to eq(5)
        expect(read_timeout).to eq(5)

        http = instance_double(Net::HTTP)
        allow(http).to receive(:request) do |request|
          captured_request = request
          response
        end
        block.call(http)
      end

      result = described_class.new(base_url: "https://open-meteo.example.test/v1/forecast").forecast(latitude: 48.8535, longitude: 2.3484, unit: Forecast::Unit::FAHRENHEIT)

      expect(result[:daily_forecasts].length).to eq(7)
      expect(result[:daily_forecasts].first.date).to eq(Date.new(2026, 5, 14))
      expect(result[:daily_forecasts].first.min_temperature).to eq(11.2)
      expect(result[:daily_forecasts].first.max_temperature).to eq(20.4)
      expect(result[:current_temperature]).to eq(18.5)
      expect(captured_request.uri.host).to eq("open-meteo.example.test")
      expect(captured_request.uri.query).to include("forecast_days=7")
      expect(captured_request.uri.query).to include("timezone=auto")
      expect(captured_request.uri.query).to include("temperature_unit=fahrenheit")
      expect(CGI.unescape(captured_request.uri.query)).to include("daily=temperature_2m_max,temperature_2m_min")
      expect(captured_request.uri.query).to include("current=temperature_2m")
    end

    it "raises an error for malformed daily data" do
      response = instance_double(Net::HTTPResponse, code: "200", body: { daily: {} }.to_json)
      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        block.call(instance_double(Net::HTTP, request: response))
      end

      expect do
        described_class.new.forecast(latitude: 48.8535, longitude: 2.3484, unit: Forecast::Unit::CELSIUS)
      end.to raise_error(ExternalApi::OpenMeteoClient::Error, /daily forecast/)
    end

    it "retrieves a real seven day forecast", :aggregate_failures, :vcr do
      result = described_class.new.forecast(
        latitude: 40.7506,
        longitude: -73.9971,
        unit: Forecast::Unit::CELSIUS
      )

      expect(result[:daily_forecasts].length).to eq(7)
      expect(result[:daily_forecasts].first.date).to be_a(Date)
      expect(result[:daily_forecasts].first.min_temperature).to be_a(Numeric)
      expect(result[:daily_forecasts].first.max_temperature).to be_a(Numeric)
      expect(result[:current_temperature]).to be_a(Numeric)
    end

    it "raises an error when daily values are not arrays" do
      response = instance_double(Net::HTTPResponse, code: "200", body: {
        daily: {
          time: "2026-05-14",
          temperature_2m_min: [ 11.2 ],
          temperature_2m_max: [ 20.4 ]
        }
      }.to_json)
      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        block.call(instance_double(Net::HTTP, request: response))
      end

      expect do
        described_class.new.forecast(latitude: 48.8535, longitude: 2.3484, unit: Forecast::Unit::CELSIUS)
      end.to raise_error(ExternalApi::OpenMeteoClient::Error, /daily forecast length/)
    end

    it "raises an error for non-successful responses" do
      response = instance_double(Net::HTTPResponse, code: "503", body: "Service unavailable")
      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        block.call(instance_double(Net::HTTP, request: response))
      end

      expect do
        described_class.new.forecast(latitude: 48.8535, longitude: 2.3484, unit: Forecast::Unit::CELSIUS)
      end.to raise_error(ExternalApi::OpenMeteoClient::Error, /503/)
    end
  end
end
