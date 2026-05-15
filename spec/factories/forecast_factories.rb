# frozen_string_literal: true

FactoryBot.define do
  factory :forecast_location, class: "Forecast::Location" do
    name { "Paris, Ile-de-France, France" }
    latitude { 48.8535 }
    longitude { 2.3484 }

    initialize_with { new(name: name, latitude: latitude, longitude: longitude) }
  end

  factory :daily_forecast, class: "Forecast::DailyForecast" do
    sequence(:date) { |index| Date.new(2026, 5, 13) + index.days }
    min_temperature { 11.2 }
    max_temperature { 20.4 }

    initialize_with { new(date: date, min_temperature: min_temperature, max_temperature: max_temperature) }
  end

  factory :forecast_result, class: "Forecast::Result" do
    transient do
      daily_forecast_count { 7 }
    end

    location { build(:forecast_location) }
    current_temperature { 18.5 }
    daily_forecasts { build_list(:daily_forecast, daily_forecast_count) }
    unit { Forecast::Unit::CELSIUS }
    from_cache { false }

    initialize_with do
      Forecast::Result.success(
        location: location,
        current_temperature: current_temperature,
        daily_forecasts: daily_forecasts,
        unit: unit,
        from_cache: from_cache
      )
    end
  end

  factory :brazilian_postal_address, class: "Forecast::BrazilianPostalAddress" do
    street { "Rua Pedro José Papaiz" }
    neighborhood { "Jardim Santa Helena" }
    city { "Suzano" }
    state { "SP" }

    initialize_with { new(street: street, neighborhood: neighborhood, city: city, state: state) }
  end
end
