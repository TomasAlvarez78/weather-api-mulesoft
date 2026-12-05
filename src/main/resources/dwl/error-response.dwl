%dw 2.0
output application/json
---
{
  code: error.errorType.identifier default "INTERNAL_ERROR",
  message: error.description default "Unexpected error",
  correlationId: correlationId,
  timestamp: (now() >> "UTC") as String {format: "yyyy-MM-dd'T'HH:mm:ss'Z'"}
}
