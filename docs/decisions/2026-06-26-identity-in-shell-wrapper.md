---
date: 2026-06-26
decided_by: rudra-attri
recorded_by: Claude (KB init)
area: installer
status: accepted
source: Claude Code session, 2026-06-26; commit 21be7f2
---

Set identity and `project.cwd` in the `claude()` wrapper in `~/.zshrc`. Keep
`OTEL_RESOURCE_ATTRIBUTES` out of managed settings.

Why: both places set the same single variable, and managed settings win. With identity in
managed settings, a test install lost `project.cwd` on every record. Managed settings are
also static, so they cannot hold the current folder.

Trade-off: IDE and desktop sessions report without identity, because they do not use the
wrapper. This was accepted because most use is in the terminal.
