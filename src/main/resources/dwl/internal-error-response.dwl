%dw 2.0
output application/json
---
{
  code: "INTERNAL_ERROR",
  message: "Unexpected error processing the request",
  correlationId: correlationId,
  timestamp: (now() >> "UTC") as String {format: "yyyy-MM-dd'T'HH:mm:ss'Z'"}
}
