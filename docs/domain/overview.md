# Overview

Attri developers use Claude Code every day. This project shows Attri how it is used:
tokens, sessions, prompts, and which project each session worked in.

Claude Code can already export this data through OpenTelemetry. The export is off by
default, and it does not say which person or project a session belongs to. The
installer in this repo turns it on and adds those labels.

## Who uses it

Attri developers run the install command once on their Mac, then use `claude` as before.

## How it fits together

```text
install.sh (run once, with sudo)
  ├─ managed-settings.json   turns telemetry on, sets the endpoint
  └─ claude() in ~/.zshrc    adds who, which machine, which project
            │
Claude Code session ── OTLP over HTTPS ──> otel.attri.live ──> SigNoz
```

## What shapes the design

- Several people can share one Claude account. The account email does not identify a
  person, so the installer adds machine and user labels.
- Attri has no device management (MDM). Each developer runs the installer themselves.
- Most Claude Code use at Attri is in the terminal. The design favours the terminal
  over the IDE and the desktop app.

## What is not in this repo

- The SigNoz server and the ingest endpoint setup.
- The dashboards. They are built and edited in SigNoz.
