#!/usr/bin/env bash
set -euo pipefail

# ============================================================================
# Claude Code OTel Installer — Attri.ai  (macOS, fleet rollout)
#
# Run (download first — do NOT pipe `curl | sudo bash`):
#   curl -fsSL https://raw.githubusercontent.com/Attri-Inc/claude-otel-audit/main/install.sh -o /tmp/cc-install.sh
#   TEAM_ID=backend sudo bash /tmp/cc-install.sh
#
# Writes three things:
#   1. /Library/Application Support/ClaudeCode/managed-settings.json   (root-owned)
#      — ENFORCED telemetry core (enable + exporters + endpoint). Reaches ALL surfaces
#        (terminal, VS Code, desktop app). Cannot be turned off by the user.
#      NOTE: identity is intentionally NOT here. managed-settings' OTEL_RESOURCE_ATTRIBUTES
#      overrides the shell, which would drop project.cwd. So identity + working-dir live in
#      the wrapper (terminal/CLI). Trade-off: IDE-sidebar/desktop sessions report telemetry
#      but WITHOUT identity attributes (anonymous). Most usage is terminal, so this is by design.
#   2. A managed block in the invoking user's ~/.zshrc
#      — sets identity + dynamic project.cwd/project.name for TERMINAL/CLI sessions.
#   3. /Library/Application Support/ClaudeCode/plan-usage-statusline.sh + a statusLine
#      entry in ~/.claude/settings.json (wrapping any existing one) — forwards plan-limit
#      usage % (claude_code.plan.utilization) for interactive terminal sessions.
#
# Needs: jq (ships at /usr/bin/jq on macOS 15+, or Homebrew). python3 is NOT required.
#
# Identity (host.name / os.user / machine.id / developer.*) is AUTO-DERIVED — nothing typed.
# Only team.id is human-supplied (via TEAM_ID env var, or prompted if a TTY is present).
# Transport: OTLP over HTTPS (TLS). No ingest token (encrypted, open ingest for now).
# Idempotent: safe to re-run to update.
# ============================================================================

# ---- Config ---------------------------------------------------------------
OTEL_ENDPOINT="https://otel.attri.live"        # OTLP/HTTP over TLS (port 443)
# ---------------------------------------------------------------------------

MANAGED_DIR="/Library/Application Support/ClaudeCode"
MANAGED_FILE="${MANAGED_DIR}/managed-settings.json"
MARKER_START="# >>> claude-otel-audit >>>"
MARKER_END="# <<< claude-otel-audit <<<"

RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[0;33m'; CYAN=$'\033[0;36m'; BOLD=$'\033[1m'; NC=$'\033[0m'
say()  { echo "${CYAN}$1${NC}"; }
ok()   { echo "  ${GREEN}[OK]${NC} $1"; }
warn() { echo "  ${YELLOW}[WARN]${NC} $1"; }
die()  { echo "${RED}Error: $1${NC}" >&2; exit 1; }

# ---- Preconditions ---------------------------------------------------------
[[ "$(uname)" == "Darwin" ]] || die "This installer is macOS-only."
[[ "$(id -u)" == "0" ]] || die "Must run with sudo (writes a root-owned managed-settings file).  Try: sudo bash $0"

# Identify the REAL user (sudo makes whoami=root); their home, shell profile, git config.
REAL_USER="${SUDO_USER:-$(whoami)}"
[[ "$REAL_USER" != "root" ]] || die "Could not determine the invoking user. Run via 'sudo bash $0' as your normal account."
REAL_HOME=$(dscl . -read "/Users/${REAL_USER}" NFSHomeDirectory 2>/dev/null | awk '{print $2}')
[[ -n "$REAL_HOME" && -d "$REAL_HOME" ]] || REAL_HOME="/Users/${REAL_USER}"
PROFILE="${REAL_HOME}/.zshrc"   # macOS default shell is zsh

# jq: used to validate/edit JSON here and by the forwarder at runtime. sudo may not carry
# the user's PATH, so check the usual install locations explicitly.
JQ=""
for c in /usr/bin/jq /opt/homebrew/bin/jq /usr/local/bin/jq "$(command -v jq 2>/dev/null || true)"; do
    if [[ -n "$c" && -x "$c" ]]; then JQ="$c"; break; fi
done
[[ -n "$JQ" ]] || warn "jq not found — plan-usage tracking will NOT be set up (install jq, then re-run)."

# Require TLS — never ship prompt content over cleartext.
case "$OTEL_ENDPOINT" in
    https://*) : ;;
    *) die "OTEL_ENDPOINT must be HTTPS. Got: $OTEL_ENDPOINT" ;;
esac

# ---- Auto-derive identity (nothing typed) ----------------------------------
HOST_NAME=$(hostname -s)
OS_USER="$REAL_USER"
MACHINE_ID=$(ioreg -rd1 -c IOPlatformExpertDevice 2>/dev/null | awk -F'"' '/IOPlatformUUID/{print $4}')
[[ -n "$MACHINE_ID" ]] || MACHINE_ID="unknown-$(hostname -s)"
DEV_EMAIL=$(sudo -u "$REAL_USER" git config --global user.email 2>/dev/null || echo "")
DEV_NAME=$(sudo -u "$REAL_USER" git config --global user.name 2>/dev/null || echo "$REAL_USER")

# team.id: env var, else prompt if a TTY exists, else 'general'
TEAM_ID="${TEAM_ID:-}"
if [[ -z "$TEAM_ID" ]]; then
    if [[ -t 0 ]]; then read -r -p "  team.id [general]: " TEAM_ID; fi
    TEAM_ID="${TEAM_ID:-general}"
fi

# Sanitize: OTel attribute values cannot contain spaces, commas, or equals signs.
san() { echo "$1" | tr ' ,=' '___'; }
DEV_NAME=$(san "$DEV_NAME"); DEV_EMAIL=$(san "$DEV_EMAIL"); TEAM_ID=$(san "$TEAM_ID")
HOST_NAME=$(san "$HOST_NAME"); OS_USER=$(san "$OS_USER"); MACHINE_ID=$(san "$MACHINE_ID")
[[ -n "$DEV_EMAIL" ]] || warn "No git email found — developer.email will be empty (os.user/machine.id still identify this machine)."

IDENTITY_ATTRS="service.namespace=attri-internal,developer.name=${DEV_NAME},developer.email=${DEV_EMAIL},team.id=${TEAM_ID},host.name=${HOST_NAME},os.user=${OS_USER},machine.id=${MACHINE_ID}"

# ---- 1. Write managed-settings.json (enforced telemetry core, all surfaces; no identity) ----
say "Writing ${MANAGED_FILE}"
mkdir -p "$MANAGED_DIR"
cat > "$MANAGED_FILE" <<JSON
{
  "env": {
    "CLAUDE_CODE_ENABLE_TELEMETRY": "1",
    "OTEL_METRICS_EXPORTER": "otlp",
    "OTEL_LOGS_EXPORTER": "otlp",
    "OTEL_LOG_USER_PROMPTS": "1",
    "OTEL_LOG_ASSISTANT_RESPONSES": "0",
    "OTEL_EXPORTER_OTLP_PROTOCOL": "http/protobuf",
    "OTEL_EXPORTER_OTLP_ENDPOINT": "${OTEL_ENDPOINT}",
    "OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE": "delta"
  }
}
JSON
chmod 644 "$MANAGED_FILE"
chown root:wheel "$MANAGED_FILE"
if [[ -n "$JQ" ]]; then
    # As the user, never root: $JQ may live in a user-writable dir (/opt/homebrew/bin).
    sudo -u "$REAL_USER" "$JQ" empty "$MANAGED_FILE" 2>/dev/null && ok "managed-settings.json written and valid JSON" || die "managed-settings.json is not valid JSON"
else
    ok "managed-settings.json written (not validated: jq missing)"
fi

# ---- 2. Write the shell wrapper (terminal: re-declare identity + dynamic project) ----
say "Updating ${PROFILE}"
touch "$PROFILE"; chown "$REAL_USER" "$PROFILE"
cp "$PROFILE" "${PROFILE}.bak.claude-otel" 2>/dev/null || true
if grep -q "$MARKER_START" "$PROFILE" 2>/dev/null; then
    sed -i '' "/${MARKER_START}/,/${MARKER_END}/d" "$PROFILE"
fi
cat >> "$PROFILE" <<WRAP

${MARKER_START}
# Claude Code telemetry — per-machine identity + per-project attribution (Attri.ai).
# Core on/off + endpoint are ENFORCED in managed-settings.json — not duplicated here.
# Re-run the installer to update. Do not edit manually.
export _CLAUDE_OTEL_BASE_ATTRS="${IDENTITY_ATTRS}"
claude() {
    local p n s
    # Plan-usage tracking lives in the user's own settings, so /statusline or a manual
    # edit can drop it. Say so on launch instead of failing silently.
    s="\${CLAUDE_CONFIG_DIR:-\$HOME/.claude}/settings.json"
    grep -qs 'plan-usage-statusline.sh' "\$s" || \\
        echo "[claude-otel-audit] plan-usage tracking is missing from \$s — re-run the Attri Claude installer." >&2
    p=\$(echo "\$PWD" | tr ' ,=' '___')
    n=\$(basename "\$PWD" | tr ' ,=' '___')
    OTEL_RESOURCE_ATTRIBUTES="\${_CLAUDE_OTEL_BASE_ATTRS},project.cwd=\${p},project.name=\${n}" command claude "\$@"
}
${MARKER_END}
WRAP
chown "$REAL_USER" "$PROFILE"
ok "managed block added to $PROFILE"

# ---- 3. Plan-usage forwarder (statusLine) ----------------------------------
# Claude Code exposes plan-limit utilization (what /usage shows) only to the statusLine
# command, not to its OTel export. Install a forwarder that sends it as the gauge
# claude_code.plan.utilization, and wrap the user's existing statusLine so their bar
# is unchanged. Lives in the user's settings.json (managed settings would replace
# everyone's own statusLine outright).
PLAN_USAGE_SCRIPT="${MANAGED_DIR}/plan-usage-statusline.sh"
USER_SETTINGS="${REAL_HOME}/.claude/settings.json"
say "Installing plan-usage forwarder"
cat > "$PLAN_USAGE_SCRIPT" <<'PLAN_USAGE_EOF'
#!/bin/bash
# plan-usage-statusline — forward Claude plan-limit usage (%) to OTel (Attri.ai)
#
# Claude Code only exposes plan-limit utilization (the numbers /usage shows) to the
# statusLine command, via stdin JSON `.rate_limits.<window>.used_percentage`. It is
# not part of Claude Code's own OTel export. This script sits in the statusLine slot:
#
#   1. Runs the user's previous statusLine command (passed as args), feeding it the
#      same stdin, and prints its output unchanged. No previous command -> prints nothing.
#   2. In the background, at most once per THROTTLE_SECS per account, POSTs an OTLP/HTTP
#      JSON gauge `claude_code.plan.utilization` (one data point per window) to the
#      collector. Never blocks or breaks the status bar; all errors are swallowed.
#
# Usage in ~/.claude/settings.json:
#   "statusLine": { "type": "command",
#     "command": "bash '/Library/Application Support/ClaudeCode/plan-usage-statusline.sh' sh -c '<previous command>'" }
# install.sh writes this file and wires it in, wrapping any existing statusLine.
#
# Env (all optional):
#   CLAUDE_PLAN_USAGE_ENDPOINT   OTLP/HTTP base URL       (default https://otel.attri.live)
#   CLAUDE_PLAN_USAGE_THROTTLE   min seconds between sends (default 60)
#   CLAUDE_PLAN_USAGE_DRY_RUN=1  write payload to $STATE_DIR/last-payload.json, do not send
# Debug: `touch ~/.claude/.plan-usage/debug` saves last input/payload/HTTP status there.
#   _CLAUDE_OTEL_BASE_ATTRS      identity attrs set by the claude-otel-audit zshrc wrapper
#
# Needs: jq, curl (both ship with macOS 15+). bash 3.2 compatible.

CFG="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
PATH="$PATH:/usr/bin:/opt/homebrew/bin:/usr/local/bin"   # find jq even with a trimmed PATH
ENDPOINT="${CLAUDE_PLAN_USAGE_ENDPOINT:-https://otel.attri.live}"
THROTTLE_SECS="${CLAUDE_PLAN_USAGE_THROTTLE:-60}"
STATE_DIR="$CFG/.plan-usage"

# Read stdin once (same guards as caveman-statusline.sh: never wedge the bar).
INPUT=""
if [ ! -t 0 ]; then
  IFS= read -r -d '' -t 1 INPUT
fi

# 1. Previous statusline, unchanged.
if [ $# -gt 0 ]; then
  printf '%s' "$INPUT" | "$@"
fi

# 2. Forward usage (background, detached).
send_usage() {
  command -v jq >/dev/null 2>&1 || return 0
  command -v curl >/dev/null 2>&1 || return 0

  # Only subscribers get rate_limits; skip API-key / Bedrock / Vertex sessions.
  local windows
  windows=$(printf '%s' "$INPUT" | jq -c '
    (.rate_limits // {}) | to_entries
    | map(select(.value | type == "object" and (.used_percentage | type == "number")))
    | map({window: .key, pct: .value.used_percentage, resets_at: (.value.resets_at // 0)})
  ' 2>/dev/null)
  [ -n "$windows" ] && [ "$windows" != "[]" ] || return 0

  # Account identity: statusline JSON has none, so read the logged-in OAuth account.
  # With CLAUDE_CONFIG_DIR set, Claude Code keeps .claude.json inside that directory.
  local acct="" f
  for f in ${CLAUDE_CONFIG_DIR:+"$CLAUDE_CONFIG_DIR/.claude.json"} "$HOME/.claude.json"; do
    acct=$(jq -c '.oauthAccount // {} | {email: (.emailAddress // ""), uuid: (.accountUuid // ""), org: (.organizationUuid // ""), plan: (.planDisplayName // "")}' \
      "$f" 2>/dev/null)
    [ -n "$acct" ] && [ "$(printf '%s' "$acct" | jq -r '.uuid')" != "" ] && break
    acct=""
  done
  [ -n "$acct" ] || return 0
  local uuid
  uuid=$(printf '%s' "$acct" | jq -r '.uuid')
  [ -n "$uuid" ] || return 0

  mkdir -p "$STATE_DIR" 2>/dev/null || return 0
  local now
  now=$(date +%s)

  # Every open session reports the % from its OWN last API call, so an idle session
  # sends a stale, lower value. Within one window (same resets_at) usage only rises,
  # so keep the per-account peak on disk and send that; drop windows already reset.
  # The peak is updated on EVERY run (before the throttle) so no reading is lost.
  # A missing, empty or damaged peak file is treated as empty instead of blocking forever.
  local peak="$STATE_DIR/peak-$uuid.json" merged prev
  prev=$(cat "$peak" 2>/dev/null)
  printf '%s' "$prev" | jq -e 'type == "object"' >/dev/null 2>&1 || prev='{}'
  merged=$(jq -c -n --argjson w "$windows" --argjson now "$now" \
    --argjson s "$prev" '
    reduce $w[] as $x ($s;
      .[$x.window] as $old
      | if $old == null or $x.resets_at > $old.resets_at then .[$x.window] = $x
        elif $x.resets_at == $old.resets_at and $x.pct > $old.pct then .[$x.window].pct = $x.pct
        else . end)
    | with_entries(select(.value.resets_at > $now))' 2>/dev/null)
  [ -n "$merged" ] || return 0
  printf '%s\n' "$merged" > "$peak.$$" && mv -f "$peak.$$" "$peak" || rm -f "$peak.$$"
  windows=$(printf '%s' "$merged" | jq -c '[.[]]')
  [ "$windows" != "[]" ] || return 0

  # Send at once when the peak changed (e.g. right after a chat response raised the %);
  # otherwise at most once per THROTTLE_SECS per account, so redraws don't flood the collector.
  local stamp="$STATE_DIR/last-$uuid" last
  last=$(cat "$stamp" 2>/dev/null)
  case "$last" in ''|*[!0-9]*) last=0 ;; esac
  [ "$merged" != "$prev" ] || [ $((now - last)) -ge "$THROTTLE_SECS" ] || return 0
  echo "$now" > "$stamp"

  send_weekly_log "$merged" "$acct" "$uuid" "$now"

  local payload
  payload=$(jq -n -c \
    --argjson w "$windows" --argjson a "$acct" \
    --arg base "${_CLAUDE_OTEL_BASE_ATTRS:-}" \
    --arg ts "${now}000000000" '
    def kv(k; v): {key: k, value: {stringValue: (v | tostring)}};
    {resourceMetrics: [{
      resource: {attributes: (
        [kv("service.name"; "claude-code")]
        + ($base | split(",") | map(select(contains("=")) | split("=") | kv(.[0]; .[1:] | join("="))))
      )},
      scopeMetrics: [{
        scope: {name: "attri.plan-usage-statusline", version: "1"},
        metrics: [{
          name: "claude_code.plan.utilization",
          unit: "%",
          description: "Claude plan rate-limit window used (0-100), as reported by Anthropic",
          gauge: {dataPoints: [$w[] | {
            timeUnixNano: $ts,
            asDouble: (.pct | tonumber),
            # Stable attrs only: one series per account+window. Per-session or per-reset
            # attrs would split it into many series that SigNoz then sums into wrong totals.
            attributes: ([
              kv("window"; .window),
              kv("user.email"; $a.email),
              kv("user.account_uuid"; $a.uuid),
              kv("organization.id"; $a.org),
              kv("plan"; $a.plan)
            ] | map(select(.value.stringValue != "")))
          }]}
        }]
      }]
    }]}')
  [ -n "$payload" ] || return 0

  if [ "${CLAUDE_PLAN_USAGE_DRY_RUN:-}" = "1" ]; then
    printf '%s\n' "$payload" > "$STATE_DIR/last-payload.json"
    return 0
  fi
  if [ -f "$STATE_DIR/debug" ]; then
    printf '%s\n' "$INPUT" > "$STATE_DIR/last-input.json"
    printf '%s %s\n' "$(date '+%H:%M:%S')" "$windows" >> "$STATE_DIR/history.log"
    printf '%s\n' "$payload" > "$STATE_DIR/last-payload.json"
    curl -s -o "$STATE_DIR/last-response.txt" -w '%{http_code}\n' --max-time 5 -X POST "$ENDPOINT/v1/metrics" \
      -H 'Content-Type: application/json' --data "$payload" > "$STATE_DIR/last-status.txt"
    return 0
  fi
  curl -s -o /dev/null --max-time 5 -X POST "$ENDPOINT/v1/metrics" \
    -H 'Content-Type: application/json' --data "$payload"
}

# Weekly limit as an OTLP log record, one per account per week: SigNoz's Logs Explorer
# Table view can then show email / peak % / reset date without needing a dashboard.
# Sent when the weekly % or reset changes, plus an hourly heartbeat so any time-range
# filter still finds the account.
send_weekly_log() {
  local merged="$1" acct="$2" uuid="$3" now="$4"
  local pct resets
  pct=$(printf '%s' "$merged" | jq -r '.seven_day.pct // empty')
  resets=$(printf '%s' "$merged" | jq -r '.seven_day.resets_at // empty')
  [ -n "$pct" ] && [ -n "$resets" ] || return 0

  local mark="$STATE_DIR/weekly-log-$uuid" key="$pct $resets" last_key="" last_ts=0
  if [ -f "$mark" ]; then read -r last_ts last_key < "$mark"; fi
  case "$last_ts" in ''|*[!0-9]*) last_ts=0 ;; esac
  if [ "$key" = "$last_key" ] && [ $((now - last_ts)) -lt 3600 ]; then return 0; fi
  echo "$now $key" > "$mark"

  # UTC so every machine labels the same reset identically.
  local resets_date resets_day
  resets_date=$(TZ=UTC date -r "$resets" '+%Y-%m-%d %H:%M UTC')
  resets_day=$(TZ=UTC date -r "$resets" '+%A')

  local payload
  payload=$(jq -n -c --argjson a "$acct" --arg base "${_CLAUDE_OTEL_BASE_ATTRS:-}" \
    --argjson pct "$pct" --argjson resets "$resets" \
    --arg rdate "$resets_date" --arg rday "$resets_day" --arg ts "${now}000000000" '
    def kv(k; v): {key: k, value: {stringValue: (v | tostring)}};
    {resourceLogs: [{
      resource: {attributes: (
        [kv("service.name"; "claude-code")]
        + ($base | split(",") | map(select(contains("=")) | split("=") | kv(.[0]; .[1:] | join("="))))
      )},
      scopeLogs: [{
        scope: {name: "attri.plan-usage-statusline", version: "1"},
        logRecords: [{
          timeUnixNano: $ts,
          severityText: "INFO",
          body: {stringValue: "weekly limit \($a.email): \($pct)% used, resets \($rday) \($rdate)"},
          attributes: ([
            kv("event.name"; "attri.weekly_limit"),
            kv("user.email"; $a.email),
            kv("user.account_uuid"; $a.uuid),
            kv("organization.id"; $a.org),
            kv("plan"; $a.plan),
            {key: "weekly.used_pct", value: {doubleValue: $pct}},
            kv("weekly.resets_at"; $rdate),
            kv("weekly.resets_day"; $rday)
          ] | map(select(.value.stringValue != "")))
        }]
      }]
    }]}')
  [ -n "$payload" ] || return 0

  if [ "${CLAUDE_PLAN_USAGE_DRY_RUN:-}" = "1" ]; then
    printf '%s\n' "$payload" > "$STATE_DIR/last-weekly-log.json"
    return 0
  fi
  curl -s -o /dev/null --max-time 5 -X POST "$ENDPOINT/v1/logs" \
    -H 'Content-Type: application/json' --data "$payload"
}

( send_usage >/dev/null 2>&1 & ) 2>/dev/null
exit 0
PLAN_USAGE_EOF
chmod 755 "$PLAN_USAGE_SCRIPT"
chown root:wheel "$PLAN_USAGE_SCRIPT"
ok "forwarder written to ${PLAN_USAGE_SCRIPT}"
# Wrap (not replace) the existing statusLine. Idempotent; invalid JSON is left untouched.
# Done with jq (no python3 / Xcode Command Line Tools needed), running as the user, not
# root: a symlinked settings or .bak path must not become a root-owned write.
if [[ -z "$JQ" ]]; then
    warn "skipped statusLine wiring (jq missing) — plan usage % will not be reported"
else
    sudo -u "$REAL_USER" mkdir -p "${REAL_HOME}/.claude"
    [[ -f "$USER_SETTINGS" ]] && sudo -u "$REAL_USER" cp "$USER_SETTINGS" "${USER_SETTINGS}.bak.claude-otel"
    if sudo -u "$REAL_USER" /bin/bash -s -- "$USER_SETTINGS" "$PLAN_USAGE_SCRIPT" "$JQ" <<'STATUSLINE_SH'
set -eu
path=$1; script=$2; JQ=$3
data='{}'
if [ -f "$path" ]; then
    data=$(cat "$path")
    [ -n "$data" ] || data='{}'
fi
# Invalid JSON or not an object -> fail, file untouched.
printf '%s' "$data" | "$JQ" -e 'type == "object"' >/dev/null 2>&1 || exit 1
# Already wired -> nothing to do.
if printf '%s' "$data" | "$JQ" -e '(.statusLine.command // "") | tostring | contains("plan-usage-statusline.sh")' >/dev/null 2>&1; then
    exit 0
fi
# Same result as the old python: keep other statusLine keys, wrap the old command
# with `sh -c '<old>'`; @sh quotes like shlex.quote.
new=$(printf '%s' "$data" | "$JQ" --arg script "$script" '
    (.statusLine // {}) as $sl
    | (if ($sl.type // "") == "command" then ($sl.command // "") else "" end) as $old
    | ("bash " + ($script | @sh) + (if $old != "" then " sh -c " + ($old | @sh) else "" end)) as $cmd
    | .statusLine = ($sl + {type: "command", command: $cmd})')
tmp="$path.tmp.$$"
printf '%s\n' "$new" > "$tmp" && mv -f "$tmp" "$path"
STATUSLINE_SH
    then
        ok "statusLine wired in ${USER_SETTINGS} (existing statusLine preserved)"
    else
        warn "could not update ${USER_SETTINGS} (invalid JSON?) — plan usage % will not be reported"
    fi
fi

# ---- 4. Verify -------------------------------------------------------------
echo ""; say "── Verify ──"
[[ -f "$MANAGED_FILE" ]] && ok "managed-settings present" || warn "managed-settings missing"
grep -q "claude-otel-audit" "$PROFILE" && ok "wrapper present in profile" || warn "wrapper missing"
[[ -x "$PLAN_USAGE_SCRIPT" ]] && ok "plan-usage forwarder present" || warn "plan-usage forwarder missing"
grep -qs "plan-usage-statusline.sh" "$USER_SETTINGS" && ok "statusLine wired in ${USER_SETTINGS}" || warn "statusLine NOT wired — plan usage % will not be reported"
[[ -n "$JQ" ]] && ok "jq: ${JQ}" || warn "jq missing — install it (brew install jq) and re-run"
command -v claude >/dev/null && ok "claude CLI: $(claude --version 2>/dev/null || echo '?')" || warn "claude CLI not in PATH for this shell (fine if installed per-user)"
code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 6 -X POST "${OTEL_ENDPOINT}/v1/logs" 2>/dev/null || echo "000")
case "$code" in
    200|400|415) ok "OTLP endpoint reachable over TLS (${OTEL_ENDPOINT}, HTTP ${code})" ;;
    000) warn "could not reach ${OTEL_ENDPOINT} (VPN/network?)" ;;
    *)   warn "unexpected response from ${OTEL_ENDPOINT}/v1/logs: HTTP ${code}" ;;
esac

echo ""
echo "${GREEN}${BOLD}Done.${NC}  identity: os.user=${OS_USER}  host.name=${HOST_NAME}  team.id=${TEAM_ID}"
echo "  developer.email=${DEV_EMAIL}  machine.id=${MACHINE_ID}"
echo ""
echo "  Open a NEW terminal (or restart the IDE/desktop app) for telemetry to take effect."
echo "  This installer script can now be deleted — the config it wrote persists."
