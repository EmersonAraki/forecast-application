# frozen_string_literal: true

require "json"
require "uri"

module ExternalApi
  class NominatimClient
    class Error < ExternalApi::Error; end

    def initialize(
      base_url: Forecast::Config.nominatim_base_url,
      user_agent: Forecast::Config.nominatim_user_agent.presence || I18n.t("clients.nominatim.default_user_agent")
    )
      @base_url = base_url
      @user_agent = user_agent
    end

    def search(query:, search_mode:, country_code:)
      response = ExternalApi::HttpClient.get(
        uri: build_uri(query: query, search_mode: search_mode, country_code: country_code),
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

    attr_reader :base_url, :user_agent

    def build_uri(query:, search_mode:, country_code:)
      uri = URI(base_url)
      uri.query = URI.encode_www_form(search_params(query: query, search_mode: search_mode, country_code: country_code))
      uri
    end

    def search_params(query:, search_mode:, country_code:)
      base_params = {
        format: "jsonv2",
        limit: 1,
        countrycodes: country_code
      }

      if search_mode == Forecast::SearchMode::POSTAL_CODE
        base_params.merge(postalcode: query)
      else
        base_params.merge(q: query)
      end
    end

    def parse_results(body)
      JSON.parse(body).tap do |results|
        raise TypeError, "expected array response" unless results.is_a?(Array)
      end
    end
  end
end
