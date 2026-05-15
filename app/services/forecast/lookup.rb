# frozen_string_literal: true

class Forecast::Lookup
  CACHE_EXPIRATION = 30.minutes

  def self.call(query:, unit:, geocoder: ExternalApi::NominatimClient.new, weather_client: ExternalApi::OpenMeteoClient.new, cache: Rails.cache)
    new(
      query: query,
      unit: unit,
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

  def initialize(query:, unit:, geocoder:, weather_client:, cache:)
    @query = self.class.normalize_query(query)
    @unit = self.class.normalize_unit(unit)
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

  attr_reader :query, :unit, :geocoder, :weather_client, :cache

  def build_result
    location = geocoder.search(query)
    return Forecast::Result.no_location(unit: unit) if location.nil?

    Forecast::Result.success(
      location: location,
      daily_forecasts: weather_client.forecast(
        latitude: location.latitude,
        longitude: location.longitude,
        unit: unit
      ),
      unit: unit
    )
  end

  def cache_key
    Forecast::CacheKey.build(query: query, unit: unit)
  end
end
