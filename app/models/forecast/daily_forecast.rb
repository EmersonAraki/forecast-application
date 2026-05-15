# frozen_string_literal: true

module Forecast
  DailyForecast = Data.define(:date, :min_temperature, :max_temperature)
end
