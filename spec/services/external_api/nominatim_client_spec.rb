# frozen_string_literal: true

require "cgi"
require "rails_helper"

RSpec.describe ExternalApi::NominatimClient do
  describe "#search" do
    it "requests one jsonv2 result with a clear user agent", :aggregate_failures do
      response = instance_double(Net::HTTPResponse, code: "200", body: <<~JSON)
        [
          {
            "display_name": "Paris, Ile-de-France, France",
            "lat": "48.8534951",
            "lon": "2.3483915"
          }
        ]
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

      result = described_class.new(base_url: "https://nominatim.example.test/search").search(query: "Paris", search_mode: Forecast::SearchMode::ADDRESS, country_code: Forecast::Country::UNITED_STATES)

      expect(result.name).to eq("Paris, Ile-de-France, France")
      expect(result.latitude).to eq(48.8534951)
      expect(result.longitude).to eq(2.3483915)
      expect(captured_request.uri.host).to eq("nominatim.example.test")
      expect(captured_request["User-Agent"]).to include("ForecastApplication")
      expect(captured_request.uri.query).to include("format=jsonv2")
      expect(captured_request.uri.query).to include("limit=1")
      expect(CGI.unescape(captured_request.uri.query)).to include("q=Paris")
      expect(captured_request.uri.query).to include("countrycodes=us")
    end

    it "sends postal codes through the structured postalcode parameter", :aggregate_failures do
      response = instance_double(Net::HTTPResponse, code: "200", body: <<~JSON)
        [
          {
            "display_name": "10001, Manhattan, New York County, New York, United States",
            "lat": "40.7506",
            "lon": "-73.9971"
          }
        ]
      JSON
      captured_request = nil

      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        http = instance_double(Net::HTTP)
        allow(http).to receive(:request) do |request|
          captured_request = request
          response
        end
        block.call(http)
      end

      result = described_class.new.search(query: "10001", search_mode: Forecast::SearchMode::POSTAL_CODE, country_code: Forecast::Country::UNITED_STATES)

      expect(result.name).to include("10001")
      expect(CGI.unescape(captured_request.uri.query)).to include("postalcode=10001")
      expect(CGI.unescape(captured_request.uri.query)).not_to include("q=")
      expect(captured_request.uri.query).to include("countrycodes=us")
    end

    it "sends full addresses through the free-form query parameter", :aggregate_failures do
      response = instance_double(Net::HTTPResponse, code: "200", body: <<~JSON)
        [
          {
            "display_name": "Unter den Linden 1, Mitte, Berlin, 10117, Deutschland",
            "lat": "52.51720765",
            "lon": "13.397834399325466"
          }
        ]
      JSON
      captured_request = nil

      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        http = instance_double(Net::HTTP)
        allow(http).to receive(:request) do |request|
          captured_request = request
          response
        end
        block.call(http)
      end

      result = described_class.new.search(query: "Unter den Linden 1 Berlin", search_mode: Forecast::SearchMode::ADDRESS, country_code: Forecast::Country::GERMANY)

      expect(result.name).to include("Unter den Linden")
      expect(CGI.unescape(captured_request.uri.query)).to include("q=Unter den Linden 1 Berlin")
      expect(captured_request.uri.query).to include("countrycodes=de")
    end

    it "returns nil when Nominatim returns no results" do
      response = instance_double(Net::HTTPResponse, code: "200", body: "[]")
      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        block.call(instance_double(Net::HTTP, request: response))
      end

      expect(described_class.new.search(query: "missing place", search_mode: Forecast::SearchMode::ADDRESS, country_code: Forecast::Country::UNITED_STATES)).to be_nil
    end

    it "resolves a real postal code response", :aggregate_failures, :vcr do
      result = described_class.new.search(
        query: "10001",
        search_mode: Forecast::SearchMode::POSTAL_CODE,
        country_code: Forecast::Country::UNITED_STATES
      )

      expect(result.name).to include("New York")
      expect(result.latitude).to be_a(Float)
      expect(result.longitude).to be_a(Float)
    end

    it "raises an error for non-successful responses" do
      response = instance_double(Net::HTTPResponse, code: "503", body: "Service unavailable")
      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        block.call(instance_double(Net::HTTP, request: response))
      end

      expect do
        described_class.new.search(query: "Paris", search_mode: Forecast::SearchMode::ADDRESS, country_code: Forecast::Country::UNITED_STATES)
      end.to raise_error(ExternalApi::NominatimClient::Error, /503/)
    end

    it "raises an error when the response is not an array" do
      response = instance_double(Net::HTTPResponse, code: "200", body: { display_name: "Paris" }.to_json)
      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        block.call(instance_double(Net::HTTP, request: response))
      end

      expect do
        described_class.new.search(query: "Paris", search_mode: Forecast::SearchMode::ADDRESS, country_code: Forecast::Country::UNITED_STATES)
      end.to raise_error(ExternalApi::NominatimClient::Error, /Invalid Nominatim response/)
    end
  end
end
