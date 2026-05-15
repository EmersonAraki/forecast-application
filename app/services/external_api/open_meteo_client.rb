# frozen_string_literal: true

require "json"
require "uri"

module ExternalApi
  class OpenMeteoClient
    class Error < ExternalApi::Error; end

    def initialize(base_url: Forecast::Config.open_meteo_base_url)
      @base_url = base_url
    end

    def forecast(latitude:, longitude:, unit:)
      response = ExternalApi::HttpClient.get(
        uri: build_uri(latitude: latitude, longitude: longitude, unit: unit),
        error_class: Error,
        request_failed_message: ->(error) { I18n.t("clients.open_meteo.request_failed", message: error.message) }
      )

      raise Error, I18n.t("clients.open_meteo.http_error", code: response.code) unless response.code.to_i.between?(200, 299)

      parsed = JSON.parse(response.body)

      {
        current_temperature: parsed.dig("current", "temperature_2m"),
        daily_forecasts: build_daily_forecasts(parsed.fetch("daily"))
      }
    rescue Date::Error, JSON::ParserError, KeyError, TypeError => error
      raise Error, I18n.t("clients.open_meteo.invalid_forecast", message: error.message)
    end

    private

    attr_reader :base_url

    def build_uri(latitude:, longitude:, unit:)
      uri = URI(base_url)
      uri.query = URI.encode_www_form(
        latitude: latitude,
        longitude: longitude,
        current: "temperature_2m",
        daily: "temperature_2m_max,temperature_2m_min",
        forecast_days: 7,
        timezone: "auto",
        temperature_unit: unit
      )
      uri
    end

    def build_daily_forecasts(daily)
      dates = daily.fetch("time")
      minimums = daily.fetch("temperature_2m_min")
      maximums = daily.fetch("temperature_2m_max")

      raise Error, I18n.t("clients.open_meteo.invalid_forecast_length") unless seven_day_forecast_values?(dates, minimums, maximums)

      dates.first(7).each_with_index.map do |date, index|
        Forecast::DailyForecast.new(
          date: Date.iso8601(date),
          min_temperature: minimums.fetch(index),
          max_temperature: maximums.fetch(index)
        )
      end.freeze
    end

    def seven_day_forecast_values?(*values)
      values.all? { |value| value.is_a?(Array) && value.length >= 7 }
    end
  end
end
