---
owners: [rudra-attri]
last_verified: 2026-12-22
---
# Installer

`install.sh` sets up one Mac to report Claude Code usage. A developer downloads it and
runs it once with `sudo`. They can run it again at any time to update.

## Key files

- `install.sh`: the whole installer.
- `README.md`: the install command and the user-facing notes.

## How it works

1. **Checks.** It stops if the machine is not a Mac, if it is not run as root, if it
   cannot find the real user behind `sudo`, or if the endpoint is not `https://`.
2. **Identity.** It reads the host name, OS user, hardware ID, and git name and email.
   Only `TEAM_ID` comes from the person. Without it, the script asks if there is a
   terminal, and otherwise uses `general`.
3. **Managed settings.** It writes
   `/Library/Application Support/ClaudeCode/managed-settings.json`, owned by root. This
   turns telemetry on in the terminal, the IDE and the desktop app
   ([why](../decisions/2026-06-24-managed-settings-by-sudo-installer.md)).
4. **Wrapper.** It saves a copy of `~/.zshrc` as `~/.zshrc.bak.claude-otel`, then
   replaces its marked block. The block defines `claude()`, which adds identity and the
   current folder, then runs the real `claude`
   ([why it is here](../decisions/2026-06-26-identity-in-shell-wrapper.md)).
5. **Verify.** It checks both files, looks for the `claude` command, and sends an empty
   POST to the endpoint. HTTP 200, 400 and 415 all mean "reachable". Verify problems
   are warnings and do not fail the install.

Both changes apply to new sessions only, so the user must open a new terminal.

The repo is public so that the plain `curl` command works
([why](../decisions/2026-06-26-public-repo.md)). The script therefore holds no secrets.

## If you are changing this

- **Do not put `OTEL_RESOURCE_ATTRIBUTES` in managed settings.** It overrides the value
  from the wrapper, and `project.cwd` disappears for everyone. This happened in testing.
- **Do not rename the markers.** The script finds the old block by them. With new
  markers, a re-run leaves the old block in place. If the end marker is missing from a
  user's file, the `sed` delete runs to the end of the file.
- **The managed settings file is overwritten, not merged.** Any other managed setting on
  that Mac is lost.
- **Watch the escaping in the wrapper heredoc.** `\$` is expanded when the user runs
  `claude`; `$` is expanded at install time.
- **Resource attribute values cannot hold spaces, commas or equals signs.** `san()` and
  the wrapper replace them with `_`. Pass any new value through the same step.
- **Run user commands as the real user.** Under `sudo`, `whoami` and `git config` refer
  to root. Use `REAL_USER` and `REAL_HOME`.
- **`TEAM_ID=x sudo bash ...` depends on the sudo setup.** By default `sudo` clears the
  environment, so the value may not arrive (see
  [open questions](../open-questions.md)).
- **The JSON check needs a working `python3`.** Without one, the install stops with "not
  valid JSON", even when the file is fine.
- **The backup holds only the version before the last run.** A second run overwrites it.
