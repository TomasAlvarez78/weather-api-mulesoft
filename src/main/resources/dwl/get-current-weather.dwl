%dw 2.0
output application/json
var cityKey = lower(trim(attributes.queryParams.city default ""))
var dataset = readUrl("classpath://mock/current-weather.json", "application/json")
---
dataset[cityKey]
