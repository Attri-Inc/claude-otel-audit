---
date: 2026-06-24
decided_by: rudra-attri
recorded_by: Claude (KB init)
area: installer
status: accepted
source: Claude Code session, 2026-06-24
---

Turn telemetry on with a root-owned `managed-settings.json`, written by an installer that
each developer runs with `sudo`.

Why: Attri has no MDM to push settings to every Mac. Claude Code reads the managed
settings file wherever it came from. It covers the terminal, IDE and desktop app, and the
user's own settings cannot override it. The earlier `~/.zshrc`-only setup did neither.

Accepted limit: a user with `sudo` can still change or remove the file, and nothing puts
it back.
