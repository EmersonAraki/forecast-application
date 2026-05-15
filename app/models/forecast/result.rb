# frozen_string_literal: true

module Forecast
  class Result
    attr_reader :status, :location, :current_temperature, :daily_forecasts, :unit, :message

    def self.success(location:, current_temperature:, daily_forecasts:, unit:, from_cache: false)
      new(
        status: :success,
        location: location,
        current_temperature: current_temperature,
        daily_forecasts: daily_forecasts,
        unit: unit,
        message: nil,
        from_cache: from_cache
      )
    end

    def self.validation_error(unit: Unit::CELSIUS)
      new(
        status: :validation_error,
        location: nil,
        current_temperature: nil,
        daily_forecasts: [].freeze,
        unit: unit,
        message: I18n.t("forecasts.errors.blank_query"),
        from_cache: false
      )
    end

    def self.no_location(unit: Unit::CELSIUS)
      new(
        status: :no_location,
        location: nil,
        current_temperature: nil,
        daily_forecasts: [].freeze,
        unit: unit,
        message: I18n.t("forecasts.errors.no_location"),
        from_cache: false
      )
    end

    def self.external_error(unit: Unit::CELSIUS)
      new(
        status: :external_error,
        location: nil,
        current_temperature: nil,
        daily_forecasts: [].freeze,
        unit: unit,
        message: I18n.t("forecasts.errors.external_error"),
        from_cache: false
      )
    end

    def initialize(status:, location:, current_temperature:, daily_forecasts:, unit:, message:, from_cache:)
      @status = status
      @location = location
      @current_temperature = current_temperature
      @daily_forecasts = daily_forecasts.freeze
      @unit = unit
      @message = message
      @from_cache = from_cache
    end

    def success?
      status == :success
    end

    def validation_error?
      status == :validation_error
    end

    def no_location?
      status == :no_location
    end

    def external_error?
      status == :external_error
    end

    def from_cache?
      @from_cache
    end

    def cached_copy
      self.class.success(
        location: location,
        current_temperature: current_temperature,
        daily_forecasts: daily_forecasts,
        unit: unit,
        from_cache: true
      )
    end
  end
end
