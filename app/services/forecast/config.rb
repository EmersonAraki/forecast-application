# frozen_string_literal: true

class Forecast::Config
  RateLimit = Data.define(:count, :window, :store)

  def self.default_unit
    Rails.configuration.x.forecast.default_unit
  end

  def self.nominatim_user_agent
    Rails.configuration.x.forecast.nominatim_user_agent
  end

  def self.rate_limit
    RateLimit.new(
      count: Rails.configuration.x.forecast.rate_limit_count,
      window: Rails.configuration.x.forecast.rate_limit_window,
      store: Rails.configuration.x.forecast.rate_limit_store
    )
  end
end
