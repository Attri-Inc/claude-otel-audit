---
paths:
  - "install.sh"
---
# Telemetry data: read before changing

- Collect prompts, not Claude's responses. Keep `OTEL_LOG_ASSISTANT_RESPONSES` at `0`; unset, it follows `OTEL_LOG_USER_PROMPTS`.
- Do not add `OTEL_LOG_TOOL_DETAILS`, `OTEL_LOG_TOOL_CONTENT` or `OTEL_LOG_RAW_API_BODIES`.
- The endpoint must be HTTPS, with `http/protobuf`.
- Tell people apart by `os.user`, `host.name` and `machine.id`, never by the Claude account email.
- Do not rename or remove a label without checking the SigNoz dashboards.
- Label values cannot contain spaces, commas or equals signs. Use `san()`.

Full context: docs/areas/telemetry-data.md
