#!/bin/bash
# Shared helpers for Codex hooks.

# Windows: a native jq.exe writes CRLF for every newline, which breaks `read -r`
# and line parsing. -b keeps LF.
# A Scoop shim (scoop/shims/jq.exe) starts the real jq.exe as a second process.
# Putting apps/jq/current first on PATH saves one process start per jq call.
scoop_root() {
  local re='^([A-Za-z]):[\\/](.*)$' lo=abcdefghijklmnopqrstuvwxyz up=ABCDEFGHIJKLMNOPQRSTUVWXYZ c pre
  SCOOP_ROOT=${SCOOP:-$HOME/scoop}
  if [[ $SCOOP_ROOT =~ $re ]]; then
    c=${BASH_REMATCH[1]} SCOOP_ROOT=${BASH_REMATCH[2]//\\//}
    if [[ $up == *"$c"* ]]; then pre=${up%%"$c"*}; c=${lo:${#pre}:1}; fi
    SCOOP_ROOT=/$c/$SCOOP_ROOT
  fi
}
case $OSTYPE in msys* | cygwin*)
  jq() { command jq -b "$@"; }
  scoop_root
  if [[ -x $SCOOP_ROOT/apps/jq/current/jq.exe ]]; then PATH=$SCOOP_ROOT/apps/jq/current:$PATH; fi
  ;;
esac
