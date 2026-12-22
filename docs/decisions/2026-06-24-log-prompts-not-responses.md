---
date: 2026-06-24
decided_by: rudra-attri
recorded_by: Claude (KB init)
area: telemetry-data
status: accepted
source: Claude Code session, 2026-06-24; prompt logging first added in commit 429656b
---

Collect the text of user prompts (`OTEL_LOG_USER_PROMPTS=1`), with the folder and project.
Do not collect Claude's responses (`OTEL_LOG_ASSISTANT_RESPONSES=0`).

Why: the prompt and the project show what the work is. Responses would make the data
heavy and are not needed for that.
