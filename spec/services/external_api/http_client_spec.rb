# frozen_string_literal: true

require "rails_helper"

RSpec.describe ExternalApi::HttpClient do
  describe ".get" do
    it "performs get requests with configured timeouts and headers", :aggregate_failures do
      uri = URI("https://example.test/weather")
      response = instance_double(Net::HTTPResponse)
      captured_request = nil

      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        expect(use_ssl).to eq(true)
        expect(open_timeout).to eq(described_class::OPEN_TIMEOUT)
        expect(read_timeout).to eq(described_class::READ_TIMEOUT)

        http = instance_double(Net::HTTP)
        allow(http).to receive(:request) do |request|
          captured_request = request
          response
        end
        block.call(http)
      end

      result = described_class.get(
        uri: uri,
        headers: { "User-Agent" => "ForecastApplication/1.0" },
        request_failed_message: ->(error) { "request failed: #{error.message}" }
      )

      expect(result).to eq(response)
      expect(captured_request["User-Agent"]).to eq("ForecastApplication/1.0")
    end

    it "raises the provided error class for network failures" do
      error_class = Class.new(ExternalApi::Error)
      uri = URI("https://example.test/weather")

      allow(Net::HTTP).to receive(:start).and_raise(Net::ReadTimeout, "execution expired")

      expect do
        described_class.get(
          uri: uri,
          error_class: error_class,
          request_failed_message: ->(error) { "request failed: #{error.message}" }
        )
      end.to raise_error(error_class, /request failed/)
    end
  end
end
