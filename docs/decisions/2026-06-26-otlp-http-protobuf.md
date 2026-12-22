---
date: 2026-06-26
decided_by: rudra-attri
recorded_by: Claude (KB init)
area: telemetry-data
status: accepted
source: Claude Code session, 2026-06-26; commit 21be7f2
---

Use OTLP over `http/protobuf`. Do not use gRPC.

Why: the working HTTPS endpoint accepts OTLP over HTTP. The earlier gRPC setup was not
encrypted, and gRPC over TLS would need extra server work. Both carry the same data.
