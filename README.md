# Forecast Application

Ruby on Rails application that retrieves a 7-day forecast by postal code, zip code, or address. It uses Nominatim for geocoding, Open-Meteo for forecast data, and ViaCEP as a Brazilian postal-code fallback.

## Requirements

- Ruby 4.0.3
- Bundler
- Docker and Docker Compose, if running with Docker

## Configuration

The app reads forecast settings from environment variables.

| Variable | Default | Description |
| --- | --- | --- |
| `FORECAST_DEFAULT_UNIT` | `celsius` | Default temperature unit. Supports `celsius` and `fahrenheit`. |
| `FORECAST_NOMINATIM_USER_AGENT` | `ForecastApplication/1.0` | User-Agent sent to Nominatim. Set this to identify your app. |
| `FORECAST_NOMINATIM_BASE_URL` | `https://nominatim.openstreetmap.org/search` | Nominatim search endpoint. |
| `FORECAST_OPEN_METEO_BASE_URL` | `https://api.open-meteo.com/v1/forecast` | Open-Meteo forecast endpoint. |
| `FORECAST_VIA_CEP_BASE_URL` | `https://viacep.com.br/ws` | ViaCEP endpoint used for Brazilian postal-code fallback. |
| `FORECAST_RATE_LIMIT_COUNT` | `30` | Number of forecast requests allowed per rate limit window. |
| `FORECAST_RATE_LIMIT_WINDOW_SECONDS` | `3600` | Rate limit window in seconds. |
| `SECRET_KEY_BASE` | none | Required for Docker production mode. |
| `FORECAST_DOCKER_PORT` | `3000` | Host port used by Docker Compose. |
| `RAILS_ALLOWED_HOSTS` | `localhost,127.0.0.1` | Comma-separated hosts allowed in production. |
| `RAILS_FORCE_SSL` | `false` | Enables Rails SSL redirects and secure cookies in production. |

Nominatim, Open-Meteo, and ViaCEP do not require API keys for this app. If a paid provider is added later, store its key in env or Rails credentials and keep it out of git.

For local development:

```bash
cp .env.example .env
```

For Docker:

```bash
cp .env.docker.example .env.docker
bin/rails secret
```

Paste the generated secret into `SECRET_KEY_BASE` in `.env.docker`.

## Run Locally

Install dependencies:

```bash
bin/setup --skip-server
```

Start Rails:

```bash
bin/dev
```

Open:

```text
http://localhost:3000
```

## Run With Docker

Run with built-in local defaults:

```bash
docker compose up --build
```

Open:

```text
http://localhost:3000
```

Run with `.env.docker` overrides:

```bash
docker compose --env-file .env.docker up --build
```

Stop Docker:

```bash
docker compose down
```

The Docker setup runs Rails in production mode and maps `FORECAST_DOCKER_PORT` to the container.

## How To Use The App

1. Open the home page.
2. Enter a postal code, zip code, or address.
3. Choose whether the input is a postal/zip code or an address/location name.
4. Choose a country. The default is United States.
5. Choose Celsius or Fahrenheit.
6. Submit the form.
7. Review the location name, current temperature, and 7-day forecast table with minimum and maximum temperatures.

Examples:

```text
10001
New York, NY 10001
1600 Pennsylvania Avenue NW, Washington, DC
Toronto M5V
Berlin 10115
08674290
```

When a result comes from the 30-minute cache, the page displays a `Retrieved from cache` indicator above the forecast table.

## How Location Search Works

The app converts the user input into latitude and longitude, then sends those coordinates to Open-Meteo to retrieve the forecast.

Postal/zip code mode sends a structured Nominatim request with `postalcode` and the selected `countrycodes` value. Address/location mode sends a free-form `q` request with the selected country filter.

Brazilian postal codes can be missing from Nominatim/OpenStreetMap data. For Brazil postal-code searches, the app first tries Nominatim directly. If that returns no result, it resolves the CEP with ViaCEP and tries Nominatim again with address fallbacks, ending at city/state level when a street-level match is unavailable. For example, `08674290` resolves through ViaCEP to Suzano, SP and can return a city-level forecast.

## Caching

Forecast responses are cached for 30 minutes by normalized query, country, search mode, and temperature unit. Repeating the same search during that window returns the cached forecast and shows the cache indicator.

Cached forecasts bypass the lookup rate limit. Cache misses are still rate limited.

## Tests

Run the test suite:

```bash
bundle exec rspec
```

External API specs use VCR cassettes in `spec/cassettes`, so recorded Nominatim, Open-Meteo, and ViaCEP examples replay without repeated network calls.
