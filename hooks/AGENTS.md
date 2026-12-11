# Hook portability
- Hooks run on macOS (BSD tools, bash 3.2), Linux (GNU tools), and Windows Git Bash. Run `bash hooks/test-hooks.sh` before you commit; CI runs it on all three. Reason: a hook that passes on one system can fail on another.
- Check a tool with `command -v` before you use it, for example `sd`, `eza`, `fd`, `rg`, and `trash`. Reason: some machines lack them, and the agent then gets `command not found`.
- Source `lib.sh` in every hook that calls `jq` with the bare-name `BASH_SOURCE[0]` fallback, and send path input on stdin, not as a `jq --arg` argument. Reason: a native `jq.exe` writes CRLF (`lib.sh` adds `-b`) and sits behind a Scoop shim (`lib.sh` puts the direct folder first), and MSYS rewrites an argument such as `/usr/bin/git`.
- Keep Bash command policies in `policy/default.codexpolicy` and `AGENTS.md` instead of adding PreToolUse Bash guard hooks.
