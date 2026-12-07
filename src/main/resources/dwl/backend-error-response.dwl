%dw 2.0
output application/json
var isTimeout = (error.errorType.namespace default "") == "HTTP" and (error.errorType.identifier default "") == "TIMEOUT"
---
{
  code: if (isTimeout) "BACKEND_TIMEOUT" else "BACKEND_UNAVAILABLE",
  message: if (isTimeout) "Weather provider timed out" else "Weather provider unavailable",
  correlationId: correlationId,
  timestamp: (now() >> "UTC") as String {format: "yyyy-MM-dd'T'HH:mm:ss'Z'"}
}
