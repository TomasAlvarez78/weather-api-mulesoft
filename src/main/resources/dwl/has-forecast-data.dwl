%dw 2.0
output application/java
var daily = payload.daily
---
not isEmpty(
  (daily.time default [])
    map ((date, i) -> daily.temperature_2m_min[i] default daily.temperature_2m_max[i])
    filter ($ != null))
