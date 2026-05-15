# frozen_string_literal: true

Rails.application.configure do
  positive_integer = lambda do |name, default|
    value = Integer(ENV.fetch(name, default), exception: false)
    value&.positive? ? value : default
  end

  config.x.forecast.default_unit = ENV.fetch("FORECAST_DEFAULT_UNIT", "celsius")
  config.x.forecast.nominatim_user_agent = ENV["FORECAST_NOMINATIM_USER_AGENT"]
  config.x.forecast.nominatim_base_url = ENV.fetch("FORECAST_NOMINATIM_BASE_URL", "https://nominatim.openstreetmap.org/search")
  config.x.forecast.open_meteo_base_url = ENV.fetch("FORECAST_OPEN_METEO_BASE_URL", "https://api.open-meteo.com/v1/forecast")
  config.x.forecast.via_cep_base_url = ENV.fetch("FORECAST_VIA_CEP_BASE_URL", "https://viacep.com.br/ws")
  config.x.forecast.rate_limit_count = positive_integer.call("FORECAST_RATE_LIMIT_COUNT", 30)
  config.x.forecast.rate_limit_window = positive_integer.call("FORECAST_RATE_LIMIT_WINDOW_SECONDS", 1.hour.to_i).seconds
  config.x.forecast.rate_limit_store = Rails.env.test? ? ActiveSupport::Cache::MemoryStore.new : Rails.cache
end
