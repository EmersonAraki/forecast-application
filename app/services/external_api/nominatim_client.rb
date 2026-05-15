# frozen_string_literal: true

require "json"
require "uri"

module ExternalApi
  class NominatimClient
    class Error < ExternalApi::Error; end

    BASE_URL = "https://nominatim.openstreetmap.org/search"

    def initialize(user_agent: Forecast::Config.nominatim_user_agent.presence || I18n.t("clients.nominatim.default_user_agent"))
      @user_agent = user_agent
    end

    def search(query)
      response = ExternalApi::HttpClient.get(
        uri: build_uri(query),
        headers: { "User-Agent" => user_agent },
        error_class: Error,
        request_failed_message: ->(error) { I18n.t("clients.nominatim.request_failed", message: error.message) }
      )
      raise Error, I18n.t("clients.nominatim.http_error", code: response.code) unless response.code.to_i.between?(200, 299)

      first_result = parse_results(response.body).first
      return nil if first_result.nil?

      Forecast::Location.new(
        name: first_result.fetch("display_name"),
        latitude: Float(first_result.fetch("lat")),
        longitude: Float(first_result.fetch("lon"))
      )
    rescue ArgumentError, JSON::ParserError, KeyError, TypeError => error
      raise Error, I18n.t("clients.nominatim.invalid_response", message: error.message)
    end

    private

    attr_reader :user_agent

    def build_uri(query)
      uri = URI(BASE_URL)
      uri.query = URI.encode_www_form(
        q: query,
        format: "jsonv2",
        limit: 1
      )
      uri
    end

    def parse_results(body)
      JSON.parse(body).tap do |results|
        raise TypeError, "expected array response" unless results.is_a?(Array)
      end
    end
  end
end
