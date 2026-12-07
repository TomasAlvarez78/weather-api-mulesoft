%dw 2.0
output application/json
var cityKey = lower(trim(attributes.queryParams.city default ""))
var dataset = readUrl("classpath://mock/cities.json", "application/json")
---
dataset[cityKey]
