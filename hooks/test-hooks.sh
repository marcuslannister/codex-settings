#!/bin/bash
# Self-check for Codex hooks (lib.sh, context-handoff.sh, and install.sh).
cd "$(dirname "$0")" || exit 1
fail=0 checks=0
unset SCOOP
source ./lib.sh

fixtures=$(mktemp -d "${TMPDIR:-/tmp}/codex-hooks.XXXXXX") || exit 1
handoff_tmp=$(mktemp -d "${TMPDIR:-/tmp}/handoff-test.XXXXXX") || exit 1
trap 'rm -rf "$fixtures" "$handoff_tmp"' EXIT

# --- lib.sh: jq -b CRLF preservation and Scoop PATH resolution ------------------------------------
crlf_text=$'a\r\nb'
checks=$((checks + 1))
crlf_back=$(printf '%s' "$crlf_text" | jq -Rsc '{c:.}' | jq -r '.c')
[[ $crlf_back == "$crlf_text" ]] || { echo "FAIL lib.sh jq -b: CR LF did not survive round trip"; fail=$((fail + 1)); }

sj=$fixtures/scoop/apps/jq/current
mkdir -p "$sj" "$fixtures/scoop/shims"; : > "$sj/jq.exe"; chmod +x "$sj/jq.exe"
gs=$(HOME=$fixtures PATH="$fixtures/scoop/shims:$PATH" "$BASH" -c 'OSTYPE=msys; source ./lib.sh; echo "${PATH%%:*}"')
checks=$((checks + 1)); [ "$gs" = "$sj" ] || { echo "FAIL lib.sh: Scoop jq folder not first on PATH: $gs"; fail=$((fail + 1)); }

no_scoop=$(HOME=$fixtures PATH="$PATH" "$BASH" -e -c 'OSTYPE=msys; source ./lib.sh; echo sourced')
checks=$((checks + 1)); [ "$no_scoop" = sourced ] || { echo "FAIL lib.sh: source failed when Scoop jq was absent: $no_scoop"; fail=$((fail + 1)); }

scoop_root_is() {
  checks=$((checks + 1))
  gr=$(unset SCOOP; [ "$2" = - ] || export SCOOP=$2; HOME=/h "$BASH" -c 'source ./lib.sh; scoop_root; echo "$SCOOP_ROOT"')
  [ "$gr" = "$1" ] || { echo "FAIL lib.sh: scoop_root gave [$gr], expected [$1], for SCOOP=$2"; fail=$((fail + 1)); }
}
scoop_root_is /d/Scoop 'D:\Scoop'
scoop_root_is /d/Scoop 'D:/Scoop'
scoop_root_is /h/scoop -

# --- install.sh: strips retired PreToolUse/format-json hooks and installs context-handoff.sh ------
inst_home=$fixtures/codex-home
mkdir -p "$inst_home"
cat > "$inst_home/hooks.json" <<'JSON'
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          {"type": "command", "command": "bash '/old/hooks/enforce-modern-cli.sh'"},
          {"type": "command", "command": "bash '/old/hooks/block-git-destructive.sh'"}
        ]
      },
      {
        "matcher": "Bash|Read",
        "hooks": [{"type": "command", "command": "bash '/old/hooks/redirect-to-anvil.sh'"}]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "Write|Edit|MultiEdit",
        "hooks": [{"type": "command", "command": "bash '/old/hooks/format-json.sh'"}]
      },
      {
        "hooks": [{"type": "command", "command": "bash '/old/hooks/context-handoff.sh'"}]
      }
    ],
    "SessionStart": [
      {
        "hooks": [{"type": "command", "command": "bash '/custom/herdr-agent-state.sh' session"}]
      }
    ]
  }
}
JSON
CODEX_HOME=$inst_home "$BASH" ./install.sh >/dev/null
checks=$((checks + 1))
jq -e '
  (.hooks | has("PreToolUse") | not)
  and (.hooks.PostToolUse | length == 1)
  and (.hooks.PostToolUse[0].hooks[0].command | contains("/hooks/context-handoff.sh"))
  and (.hooks.SessionStart[0].hooks[0].command | contains("herdr-agent-state.sh"))
' "$inst_home/hooks.json" >/dev/null || { echo "FAIL install.sh: unexpected hooks.json: $(cat "$inst_home/hooks.json")"; fail=$((fail + 1)); }

# --- context-handoff.sh ---------------------------------------------------------------------------
HANDOFF=./context-handoff.sh
rollout() {
  printf '%s\n' '{"type":"session_meta","payload":{}}' \
    "{\"type\":\"event_msg\",\"payload\":{\"type\":\"token_count\",\"info\":{\"total_token_usage\":{\"total_tokens\":9000000},\"last_token_usage\":{\"total_tokens\":$2}}}}" \
    '{"type":"event_msg","payload":{"type":"token_count","info":null}}' > "$1"
}

handoff() {
  checks=$((checks + 1))
  local out rc=0 want=""
  out=$(printf '{"session_id":"%s","transcript_path":"%s"%s}' "$2" "$3" "${4:-}" |
    TMPDIR=$handoff_tmp "$HANDOFF" 2>/dev/null) || rc=$?
  [ "$1" = warn ] && want="Context fill is ${FILL:-360000} tokens (handoff threshold ${HANDOFF_TOKENS:-360000} tokens). Read $HOME/Projects/agent-scripts/global/rules/handoff.md and hand off now."
  actual=$(jq -r '.hookSpecificOutput.additionalContext // empty' <<<"$out" 2>/dev/null)
  if [ "$rc" != 0 ] || [ "$actual" != "$want" ]; then
    echo "FAIL context-handoff.sh: expected $1 (exit 0), got exit $rc, '$actual' for session $2"
    fail=$((fail + 1))
  fi
}

export HERDR_ENV=1
unset HANDOFF_TOKENS
rollout "$handoff_tmp/below" 359999
rollout "$handoff_tmp/at" 360000
handoff none s-below "$handoff_tmp/below"
FILL=360000 handoff warn s-at "$handoff_tmp/at"
handoff none s-at "$handoff_tmp/at"
HERDR_ENV='' handoff none s-no-herdr "$handoff_tmp/at"
handoff none s-sub "$handoff_tmp/at" ',"agent_id":"a1"'
FILL=360000 handoff warn s-sub "$handoff_tmp/at"
rollout "$handoff_tmp/gap" 360000
yes '{"type":"response_item","payload":{"type":"function_call_output"}}' | head -n 20000 >> "$handoff_tmp/gap"
checks=$((checks + 1)); [ "$(wc -c < "$handoff_tmp/gap")" -gt 1048576 ] || { echo "FAIL context-handoff.sh: the gap fixture is under 1 MiB"; fail=$((fail + 1)); }
FILL=360000 handoff warn s-gap "$handoff_tmp/gap"
rollout "$handoff_tmp/low" 5000
HANDOFF_TOKENS=1000 FILL=5000 handoff warn s-low "$handoff_tmp/low"
handoff none s-gone "$handoff_tmp/missing"
: > "$handoff_tmp/empty"
handoff none s-empty "$handoff_tmp/empty"
HANDOFF_TOKENS=abc handoff none s-bad "$handoff_tmp/at"

echo "$((checks - fail)) passed, $fail failed"
exit $((fail > 0))
