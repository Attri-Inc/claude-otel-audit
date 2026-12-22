---
owners: [rudra-attri]
last_verified: 2026-12-22
---
# Telemetry data

What Claude Code sends once the installer has run, which labels it carries, and where
it lands. Claude Code produces the data. This repo only switches it on and labels it.

## Key files

- `install.sh`, the `env` block: which data is sent, and where.
- `install.sh`, `IDENTITY_ATTRS` and `claude()`: the labels.

## What is sent

- **Metrics**: tokens, cost, sessions, active time, lines of code, commits, pull requests.
- **Logs**: one event per prompt, API request, tool result and error.
- **Prompt text**: yes, in full, because `OTEL_LOG_USER_PROMPTS` is `1`.
- **Claude's responses**: no, because `OTEL_LOG_ASSISTANT_RESPONSES` is `0`
  ([why](../decisions/2026-06-24-log-prompts-not-responses.md)). Keep it set: when it is
  unset, Claude Code uses the value of `OTEL_LOG_USER_PROMPTS`. Macs installed before
  this setting was added need the installer run again.
- **Tool details, tool content and raw API bodies**: not switched on. The matching flags
  (`OTEL_LOG_TOOL_DETAILS`, `OTEL_LOG_TOOL_CONTENT`, `OTEL_LOG_RAW_API_BODIES`) are left
  unset on purpose.

## Labels

| Label | Source | Notes |
| --- | --- | --- |
| `service.namespace` | Fixed: `attri-internal` | |
| `developer.name`, `developer.email` | Global git config | Email can be empty |
| `team.id` | Typed by the person | For grouping only |
| `host.name`, `os.user`, `machine.id` | The Mac | The reliable way to tell people and machines apart |
| `project.cwd`, `project.name` | Folder where `claude` started | Does not follow a later folder change |

Claude Code adds its own `user.email`. That is the Claude account, which people share.
Do not use it to identify a person
([why](../decisions/2026-06-24-machine-identity-not-account.md)).

Only sessions started through the `claude()` wrapper carry the labels in this table.
IDE, desktop and scripted sessions still report, but without them. In SigNoz they group
under a blank name. A blank row is many sessions, not one person.

## How it travels

OTLP as `http/protobuf` to `https://otel.attri.live`
([endpoint](../decisions/2026-06-25-use-existing-https-endpoint.md),
[protocol](../decisions/2026-06-26-otlp-http-protobuf.md)). There is no ingest token;
transport is TLS only ([why](../decisions/2026-06-26-no-ingest-token.md)).

## Where it lands

SigNoz, at `https://signoz.attri.live`. The dashboards live there and not in this repo
([why](../decisions/2026-03-16-dashboard-lives-in-signoz.md)).

## If you are changing this

- **Renaming or removing a label breaks SigNoz panels.** Nothing in this repo will show
  it. Check the dashboards first.
- **A new `OTEL_LOG_*` flag can send much more**, including file contents and whole
  conversations. Ask `rudra-attri` before you add one.
- **Claude Code changes what it sends between versions.** Check its
  [monitoring docs](https://code.claude.com/docs/en/monitoring-usage) before you rely on
  a default.
- **Keep the endpoint on HTTPS.** Prompt text travels on it. The installer refuses
  anything else.
- **A change reaches a Mac only when its owner runs the installer again.** Expect old and
  new formats in SigNoz at the same time.
