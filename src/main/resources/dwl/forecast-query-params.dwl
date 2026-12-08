%dw 2.0
output application/java
---
{
  latitude: vars.forecastCity.latitude as String,
  longitude: vars.forecastCity.longitude as String,
  daily: "temperature_2m_max,temperature_2m_min,weather_code",
  forecast_days: vars.days as String,
  timezone: vars.forecastCity.timezone
}
