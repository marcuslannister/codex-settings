# Changelog

## Unreleased

- `docs/agents/domain.md` names `GLOSSARY.md`, not `CONTEXT.md`, as the glossary file.
- Retire the command guard, formatting, Anvil redirect, and custom Nowledge capture hooks. Keep context handoff as the only repository-managed hook. Put shell command rules in `policy/default.codexpolicy` and `AGENTS.md`. Remove unused per-task policies and the LiteLLM config.
- Rename the Anvil file server to `anvil-emacs-eval` so its configured name matches the exposed tool names.
- Keep Windows hooks running when Scoop has no direct `jq.exe` install.
- `hooks/block-git-destructive.sh` now denies a `git push` that removes remote refs: `--delete`, `-d`, `--mirror`, `--prune`, or a `:<ref>` refspec. It also reads a shortened long option (`--de`, `--force-w`, `--amen`). Before, these passed. Quoting tricks and Git config still pass, so the hook stops mistakes, not a hostile command. Codex and the Antigravity `guards` plugin use this hook, so run such a push yourself when you want it.
- `hooks/gh-json.sh`: the header comment and the two deny messages no longer name a shared cache or the real token. They give the reason for each block: `--paginate` pulls every page, and a read without `--json` returns unstructured output. The checks do not change.

- Ignore `worktrees/`, where Codex keeps its worktrees, so a worktree no longer leaves the repository dirty.
- Ignore `mention_usage.json`, Codex runtime state, so it no longer leaves the repository dirty.
- Ignore `slash_command_usage.json`, Codex runtime state, so it no longer leaves the repository dirty.

- `hooks/enforce-modern-cli.sh` no longer denies `ls`; the command runs as typed. In Claude Code the same deny cost one extra call for 84 of 282 `ls` calls in 30 days. The Antigravity `guards` adapter runs this hook, so agy no longer denies `ls` either. `grep` stays denied. `hooks/test-hooks.sh` uses `grep` for the parser cases that used `ls`.
- Ignore Codex runtime state: lock files, `*.log.previous`, `.hook-trust/`, the app-server folders, `packages/` (the app-server binaries, which jj refused to snapshot), `mcp-oauth-locks/`, `tui-thread-reference-capabilities/`, `transcription-history.jsonl`, and the `hooks.json.*` backups.

- Stop the hooks from reading a heredoc body as commands. `lib.sh` has a new `strip_heredocs`, which `read_command` runs first: it drops the body and end word of each heredoc, so `cat >> f <<'EOF'` with a body line that starts with `set`, `env`, or `export` is no longer denied as an environment dump (the same for `block-git-destructive`, `gh-json`, and `enforce-modern-cli`). A body stays checked when the command runs a shell or a script anywhere (`sh`, `bash`, `ssh`, `su`, `sudo -i`, `sudo -s`, `source`, `eval`, `. file`, `./file`, `/path/file.sh`; any letter case), so a body that a later `bash /tmp/fix.sh` runs is still read. An unquoted body keeps its lines with `$` or a backtick, because they expand. A `\` at the end of a line joins the next line first, and an end word with quotes inside (`E"O"F`) is the word without them.

- Make the hooks work on Linux and Windows (Git Bash), not only macOS. `lib.sh` reads the `stat` mtime with GNU `stat -c %Y` first: the old order made `redirect-to-anvil.sh` exit 1 with no decision on every second call. Under MSYS, `lib.sh` runs `jq -b`, so a native `jq.exe` does not write CRLF; `format-json.sh` and `context-handoff.sh` source `lib.sh` for the same reason (`read -r` kept a `\r` in the rollout path, so the handoff warning never fired). `enforce-modern-cli.sh` rewrites or denies toward `rg`, `eza`, `fd`, and `sd` only when `command -v` finds the tool. `test-hooks.sh` sends the command on stdin (MSYS rewrote `/usr/bin/...` arguments) and prints `N passed, M failed`. `hooks/AGENTS.md` holds the portability rule, and `.github/workflows/hooks.yml` runs the tests on macOS, Linux, and Windows.

- Add a PostToolUse hook, `hooks/context-handoff.sh`: in a Herdr pane it warns the agent once per session when context fill reaches 360000 tokens (36/65 of the auto compact limit), so the agent hands off to a new tab first. `HANDOFF_TOKENS` overrides the threshold. Run `hooks/install.sh`, then review the hook with `/hooks`.
- Replace the deprecated `[features].multi_agent` with `multi_agent_v2` (stable in Codex 0.171.0): no deprecation warning at start, and `spawn_agent` and `wait_agent` still work.
- Remove seven subagents with no calls in 90 days (command-creator, deep-reflector, github-issue-fixer, insight-documenter, instruction-reflector, pr-reviewer, ui-engineer).
- Auto compact at 650000 tokens, 65% of the 1M context window (was 90%).
- Load the codegraph MCP server only in indexed repos: Codex reads `mcp_servers` from a trusted project's `.codex/config.toml`, so the global entry is gone. First-turn input in `/tmp`: 25500 → 22919 tokens with the Nowledge lean patch.
- Point `AGENTS.md` at the generated Codex instructions in the `home` repo (`~/Projects/home/AGENTS.codex.md`)

- Update the Herdr Codex integration version marker from 8 to 10
- Remove unsupported skills and voice transcription feature flags from the shared Codex configuration
- Add a portable Codex Stop hook for Nowledge Mem capture and session-scoped skill outcome reporting
- Standardize safety-hook deny and rewrite responses, allow successful hooks to exit silently, share command parsing with separator data, and add a self-check
- Preserve glob and replacement arguments in modern CLI rewrites
- Add portable installer and reusable safety hooks for Codex
- Point `AGENTS.md` to the tracked generated Codex instructions
- Add agent guidance for domain docs, GitHub issues, and triage labels
- Add the Herdr agent-state hook
- Disable Codex local Memory by default
- Remove the Codex claude-mem plugin
- Refresh shared Codex defaults and feature flags
- Slim README to config + prompts; drop unused alternate `configs/`
