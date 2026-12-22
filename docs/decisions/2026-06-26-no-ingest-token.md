---
date: 2026-06-26
decided_by: rudra-attri
recorded_by: Claude (KB init)
area: telemetry-data
status: accepted
source: Claude Code session, 2026-06-26; commit 21be7f2
---

Use no ingest token for now. Transport is TLS only.

Why: a token cannot stay secret in a script that everyone downloads, and handing one out
separately adds a step for each person. Ingest auth can be added later; it stays an open
question.
