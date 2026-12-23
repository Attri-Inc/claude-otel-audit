# Open questions

Questions nobody has answered yet, each with who must answer it. When one is
answered, record the answer as a decision and delete the question here.

- **Do we merge plan usage reporting (PR #1)?** Claude Code does not export how close an
  account is to its weekly limit. PR #1 by `ayushsolanki-attri` reads it through the
  `statusLine` command and sends it to SigNoz. It would add a third installed file, edit
  each user's `~/.claude/settings.json`, and need `jq`. The PR says the full installer has
  not been run on a clean Mac. Ask: `rudra-attri`. Raised 2026-12-21 in PR #1.
- **Do we add ingest auth?** There is no ingest token; TLS only. How would a token reach
  each Mac? Ask: `rudra-attri`. Raised 2026-06-26 by `rudra-attri`.
- **Can IDE and desktop sessions carry identity?** They skip the wrapper, so they have
  none. Newer Claude Code versions have `OTEL_RESOURCE_INCLUDE_HOST`, which adds the host
  name and machine ID and could go in managed settings. It is untested here. Ask:
  `rudra-attri`. Raised 2026-06-26 by `rudra-attri`.
- **Does the README command pass `TEAM_ID`?** `TEAM_ID=x sudo bash ...` sets the value
  before `sudo`, which clears the environment by default. The script then asks for the
  team, or uses `general`. `sudo TEAM_ID=x bash ...` avoids this. Not yet tested on a
  clean Mac. Ask: `rudra-attri`. Raised 2026-12-22 by Claude (KB init).
- **Do we support more than macOS and zsh?** Linux and Windows are not supported. On a Mac
  with bash or fish, telemetry is on but sessions have no identity or project. Ask:
  `rudra-attri`. Raised 2026-12-22 by Claude (KB init).
- **How do Macs get updates?** Nothing updates an installed Mac or shows which version it
  has. Each person must run the installer again. Ask: `rudra-attri`. Raised 2026-12-22 by
  Claude (KB init).
