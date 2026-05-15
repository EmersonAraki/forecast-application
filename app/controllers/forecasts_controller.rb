# frozen_string_literal: true

class ForecastsController < ApplicationController
  RESPONSE_STATUSES = {
    success: :ok,
    validation_error: :unprocessable_content,
    no_location: :not_found,
    external_error: :bad_gateway
  }.freeze

  rate_limit(
    to: Forecast::Config.rate_limit.count,
    within: Forecast::Config.rate_limit.window,
    only: :show,
    if: -> { rate_limited_lookup? },
    with: :rate_limit_exceeded,
    store: Forecast::Config.rate_limit.store
  )

  before_action :set_default_search_options, only: :index
  before_action :set_search_options_from_params, only: :show

  def index
  end

  def show
    return render_blank_query if blank_query?

    @result = Forecast::Lookup.call(query: @query, unit: @unit, search_mode: @search_mode, country_code: @country_code)
    render_forecast_result
  end

  private

  def set_default_search_options
    @query = ""
    @unit = Forecast::Lookup.normalize_unit(Forecast::Config.default_unit)
    @search_mode = Forecast::SearchMode::POSTAL_CODE
    @country_code = Forecast::Country::UNITED_STATES
  end

  def set_search_options_from_params
    @query = params[:query].to_s
    @unit = Forecast::Lookup.normalize_unit(params[:unit])
    @search_mode = Forecast::Lookup.normalize_search_mode(params[:search_mode])
    @country_code = Forecast::Lookup.normalize_country_code(params[:country_code])
  end

  def blank_query?
    Forecast::Lookup.normalize_query(@query).empty?
  end

  def render_blank_query
    @result = Forecast::Result.validation_error(unit: @unit)

    render :index, status: :unprocessable_content
  end

  def render_forecast_result
    render :index, status: RESPONSE_STATUSES.fetch(@result.status)
  end

  def rate_limited_lookup?
    params[:query].present? && !Forecast::Lookup.cached?(
      query: params[:query],
      unit: params[:unit],
      search_mode: params[:search_mode],
      country_code: params[:country_code]
    )
  end

  def rate_limit_exceeded
    set_search_options_from_params
    @error_message = t("forecasts.errors.rate_limited")

    render :index, status: :too_many_requests
  end
end
