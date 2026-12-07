%dw 2.0
import conditionOf from dwl::wmo_condition
output application/json
var daily = payload.daily
---
{
  city: vars.forecastCity.city,
  region: vars.forecastCity.region,
  country: vars.forecastCity.country,
  temperatureUnit: "C",
  source: "open-meteo",
  days: (daily.time default []) map (date, i) -> {
    date: date,
    min: daily.temperature_2m_min[i],
    max: daily.temperature_2m_max[i],
    condition: conditionOf(daily.weather_code[i])
  }
}
