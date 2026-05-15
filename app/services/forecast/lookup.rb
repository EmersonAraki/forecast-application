# frozen_string_literal: true

class Forecast::Lookup
  CACHE_EXPIRATION = 30.minutes

  def self.call(query:, unit:, search_mode:, country_code:, geocoder: Forecast::Geocoder.new, weather_client: ExternalApi::OpenMeteoClient.new, cache: Rails.cache)
    new(
      query: query,
      unit: unit,
      search_mode: search_mode,
      country_code: country_code,
      geocoder: geocoder,
      weather_client: weather_client,
      cache: cache
    ).call
  end

  def self.normalize_query(query)
    Forecast::SearchQuery.normalize(query)
  end

  def self.normalize_unit(unit)
    Forecast::Unit.normalize(unit)
  end

  def self.normalize_search_mode(search_mode)
    Forecast::SearchMode.normalize(search_mode)
  end

  def self.normalize_country_code(country_code)
    Forecast::Country.normalize(country_code)
  end

  def self.cached?(query:, unit:, search_mode:, country_code:, cache: Rails.cache)
    normalized_query = normalize_query(query)
    return false if normalized_query.empty?

    cache.exist?(
      Forecast::CacheKey.build(
        query: normalized_query,
        unit: normalize_unit(unit),
        search_mode: normalize_search_mode(search_mode),
        country_code: normalize_country_code(country_code)
      )
    )
  end

  def initialize(query:, unit:, search_mode:, country_code:, geocoder:, weather_client:, cache:)
    @query = self.class.normalize_query(query)
    @unit = self.class.normalize_unit(unit)
    @search_mode = self.class.normalize_search_mode(search_mode)
    @country_code = self.class.normalize_country_code(country_code)
    @geocoder = geocoder
    @weather_client = weather_client
    @cache = cache
  end

  def call
    return Forecast::Result.validation_error(unit: unit) if query.empty?

    cached_result = cache.read(cache_key)
    return cached_result.cached_copy if cached_result.present?

    result = build_result
    cache.write(cache_key, result, expires_in: CACHE_EXPIRATION) if result.success?
    result
  rescue ExternalApi::Error, JSON::ParserError, KeyError, TypeError => error
    Rails.logger.warn(I18n.t("forecasts.logs.lookup_failed", error_class: error.class, message: error.message))
    Forecast::Result.external_error(unit: unit)
  end

  private

  attr_reader :query, :unit, :search_mode, :country_code, :geocoder, :weather_client, :cache

  def build_result
    location = geocoder.search(query: query, search_mode: search_mode, country_code: country_code)
    return Forecast::Result.no_location(unit: unit) if location.nil?

    forecast_data = weather_client.forecast(
      latitude: location.latitude,
      longitude: location.longitude,
      unit: unit
    )

    Forecast::Result.success(
      location: location,
      current_temperature: forecast_data[:current_temperature],
      daily_forecasts: forecast_data[:daily_forecasts],
      unit: unit
    )
  end

  def cache_key
    Forecast::CacheKey.build(query: query, unit: unit, search_mode: search_mode, country_code: country_code)
  end
end
