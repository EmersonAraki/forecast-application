# frozen_string_literal: true

require "json"
require "uri"

module ExternalApi
  class ViaCepClient
    class Error < ExternalApi::Error; end

    def initialize(base_url: Forecast::Config.via_cep_base_url)
      @base_url = base_url
    end

    def lookup(postal_code)
      digits = postal_code.to_s.gsub(/\D/, "")
      return nil unless digits.length == 8

      response = ExternalApi::HttpClient.get(
        uri: build_uri(digits),
        error_class: Error,
        request_failed_message: ->(error) { I18n.t("clients.via_cep.request_failed", message: error.message) }
      )
      raise Error, I18n.t("clients.via_cep.http_error", code: response.code) unless response.code.to_i.between?(200, 299)

      build_address(JSON.parse(response.body))
    rescue JSON::ParserError, KeyError, TypeError => error
      raise Error, I18n.t("clients.via_cep.invalid_response", message: error.message)
    end

    private

    attr_reader :base_url

    def build_uri(digits)
      URI("#{base_url}/#{digits}/json/")
    end

    def build_address(payload)
      return nil if payload["erro"] == true

      Forecast::BrazilianPostalAddress.new(
        street: payload.fetch("logradouro"),
        neighborhood: payload.fetch("bairro"),
        city: payload.fetch("localidade"),
        state: payload.fetch("uf")
      )
    end
  end
end
