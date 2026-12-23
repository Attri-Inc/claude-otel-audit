---
date: 2026-06-25
decided_by: rudra-attri
recorded_by: Claude (KB init)
area: telemetry-data
status: accepted
source: Claude Code session, 2026-06-25
---

Send telemetry straight to `https://otel.attri.live`. Do not set up a new Caddy proxy in
front of it.

Why: the plan was to add a proxy for TLS. A check showed that this host already accepts
OTLP over HTTPS with a valid certificate, so the extra proxy was not needed.
