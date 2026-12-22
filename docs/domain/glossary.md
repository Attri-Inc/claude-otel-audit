# Glossary

Terms used in this project and what they map to in the code.

| Term | Means | In the code |
| --- | --- | --- |
| Managed settings | A Claude Code settings file that takes priority over the user's own settings and shell | `managed-settings.json`, written by `install.sh` step 1 |
| Wrapper | The shell function that runs instead of `claude` and adds the labels | `claude()` in the marked `~/.zshrc` block, step 2 |
| Marked block | The part of `~/.zshrc` that the installer owns and replaces | Between `MARKER_START` and `MARKER_END` |
| Identity | The labels that say who and which machine | `IDENTITY_ATTRS`: `developer.*`, `team.id`, `os.user`, `host.name`, `machine.id` |
| Team | A label for grouping only. It changes nothing else | `TEAM_ID`, sent as `team.id` |
| Project | The folder where `claude` was started, not a client or a repo | `project.cwd`, `project.name` |
| Account | The Claude login. It can be shared by several people | `user.email`, set by Claude Code, not by this repo |
| OTLP | The OpenTelemetry protocol that carries the data | `OTEL_EXPORTER_OTLP_*` |
| SigNoz | The tool that stores and shows the data | `https://signoz.attri.live` |
