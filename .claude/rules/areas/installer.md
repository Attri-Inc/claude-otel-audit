---
paths:
  - "install.sh"
  - "README.md"
---
# Installer: read before changing

- Never set `OTEL_RESOURCE_ATTRIBUTES` in managed settings. It overrides the wrapper and drops `project.cwd`.
- Keep `MARKER_START` and `MARKER_END` unchanged. Re-runs find the old block by them.
- The script must stay safe to run again.
- Under `sudo`, use `REAL_USER` and `REAL_HOME`, never `whoami` or `$HOME`.
- In the wrapper heredoc, `\$` expands at run time and `$` at install time.
- No secrets in the script. The repo is public, and `main` is what people download.
- Keep the README install command in step with the script.

Full context: docs/areas/installer.md
