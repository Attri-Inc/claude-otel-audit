---
date: 2026-06-24
decided_by: rudra-attri
recorded_by: Claude (KB init)
area: telemetry-data
status: accepted
source: Claude Code session, 2026-06-24
---

Tell people apart by `os.user`, `host.name` and `machine.id`. The installer reads them
from the Mac; nobody types them. Do not use the Claude account email for this.

Why: several people can use the same Claude account, so every account field is the same
for all of them.
