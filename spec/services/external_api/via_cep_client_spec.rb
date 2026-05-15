# frozen_string_literal: true

require "rails_helper"

RSpec.describe ExternalApi::ViaCepClient do
  describe "#lookup" do
    it "returns a Brazilian postal address for a valid CEP", :aggregate_failures do
      response = instance_double(Net::HTTPResponse, code: "200", body: {
        cep: "08674-290",
        logradouro: "Rua Pedro José Papaiz",
        bairro: "Jardim Santa Helena",
        localidade: "Suzano",
        uf: "SP"
      }.to_json)
      captured_request = nil

      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        expect(use_ssl).to eq(true)
        expect(open_timeout).to eq(ExternalApi::HttpClient::OPEN_TIMEOUT)
        expect(read_timeout).to eq(ExternalApi::HttpClient::READ_TIMEOUT)

        http = instance_double(Net::HTTP)
        allow(http).to receive(:request) do |request|
          captured_request = request
          response
        end
        block.call(http)
      end

      result = described_class.new(base_url: "https://viacep.example.test/ws").lookup("08674290")

      expect(captured_request.uri.to_s).to eq("https://viacep.example.test/ws/08674290/json/")
      expect(result.search_queries).to include("Suzano, SP, Brasil")
    end

    it "returns nil when ViaCEP does not find the CEP" do
      response = instance_double(Net::HTTPResponse, code: "200", body: { erro: true }.to_json)
      allow(Net::HTTP).to receive(:start) do |_host, _port, use_ssl:, open_timeout:, read_timeout:, &block|
        block.call(instance_double(Net::HTTP, request: response))
      end

      expect(described_class.new.lookup("00000000")).to be_nil
    end

    it "retrieves a real Brazilian CEP response", :aggregate_failures, :vcr do
      result = described_class.new.lookup("08674290")

      expect(result).to be_present
      expect(result.search_queries).to include("Suzano, SP, Brasil")
    end
  end
end
