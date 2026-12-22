# claude-otel-audit

A macOS installer that turns on Claude Code OpenTelemetry for Attri developers and
sends it to Attri's SigNoz. It is an internal Attri tool in a public repo. The whole
product is one bash script, `install.sh`; `README.md` is the page developers follow.

## Code instructions

- There is no build and no test suite. After every edit, run:

  ```bash
  bash -n install.sh
  shellcheck install.sh
  ```

  `shellcheck` reports only SC2015 (info) today. Do not add new findings.
- Do not run `install.sh` just to check an edit. It has no dry-run mode. It needs
  `sudo`, runs on macOS only, and changes the real machine:
  - overwrites `/Library/Application Support/ClaudeCode/managed-settings.json`
  - rewrites its marked block in `~/.zshrc`
  - sends one empty POST to `https://otel.attri.live/v1/logs`
- For a full test, ask the user to run it on their own Mac. Then open a new terminal,
  run `type claude` (it must say "shell function"), send one prompt, and find that
  session in SigNoz with `project.cwd` and `os.user` set.
- To undo a test install, delete the managed settings file and the marked block in
  `~/.zshrc`.
- Keep the script working with the bash 3.2 and BSD tools that ship with macOS
  (`sed -i ''`, `dscl`, `ioreg`).
- `main` is live: the install command downloads `install.sh` from it. A merge reaches
  the next person who runs the command.
- This repo is public. Never commit keys, tokens, internal server details, or anyone's
  usage data.

## Knowledge base

@docs/INDEX.md
