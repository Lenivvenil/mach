#!/usr/bin/env bash
# tests/scripts/run.sh — the small shell scripts, each in a temp directory with fakes for the
# programs that it would call on a real machine. Exit 0 = all passed.
# shellcheck disable=SC2016  # $1 and the like in single quotes belong to the fakes
set -uo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
T=$(mktemp -d "${TMPDIR:-/tmp}/mach-scripts.XXXXXX") && T=$(cd "$T" && pwd -P) || exit 1
trap '[ -n "${KEEP:-}" ] || rm -rf "$T"' EXIT
FAIL=0
ok() { echo "  ok   $*"; }
fail() { echo "  FAIL $*"; FAIL=$((FAIL + 1)); }
is() { if [ "$1" = "$2" ]; then ok "$3"; else fail "$3 — got '$1', expected '$2'"; fi; }
has() { if printf '%s' "$1" | grep -qF -- "$2"; then ok "$3"; else fail "$3 — '$2' not in: $1"; fi; }
hasnt() { if printf '%s' "$1" | grep -qF -- "$2"; then fail "$3 — '$2' in: $1"; else ok "$3"; fi; }

export HOME="$T/home" GIT_CONFIG_GLOBAL="$T/gitconfig" GIT_CONFIG_NOSYSTEM=1
mkdir -p "$HOME"
git config --global user.name Test
git config --global user.email test@example.invalid
git config --global init.defaultBranch main

echo "next_adr_number.sh"
next="$REPO/plugin/skills/adr-author/scripts/next_adr_number.sh"
mkdir -p "$T/adr"
is "$(ADR_DIR="$T/none" bash "$next")" 0001 "no directory"
is "$(ADR_DIR="$T/adr" bash "$next")" 0001 "empty directory"
touch "$T/adr/0002-b.md" "$T/adr/0009-c.md" "$T/adr/0001-a.md" "$T/adr/adr-template.md" "$T/adr/12-short.md"
is "$(ADR_DIR="$T/adr" bash "$next")" 0010 "0009 is not read as octal, other names are ignored"

echo "lint-prompts.sh"
lint() { OUT=$(cd "$T/lint" && bash "$REPO/scripts/lint-prompts.sh" "$@" 2>&1); RC=$?; }
mkdir -p "$T/lint/plugin/agents" "$T/lint/plugin/skills/good" "$T/lint/plugin/skills/bad" "$T/lint/bootstrap/commands"
critic() {  # critic <file> <tools> <text of the output section>
    printf -- '---\nname: critic\ndescription: Reads. NEVER writes files.\ntools: %s\nmodel: inherit\n---\n## Protocol\n## Output format\n%s\n## Hard rules\n' "$2" "$3" > "$T/lint/plugin/agents/$1"
}
fence='```'
critic good.md "Read, Grep" "$fence
{finding}
$fence"
critic writes.md "Read, Write" "$fence
{finding}
$fence"
critic nofence.md Read "{finding}"
critic noplaceholder.md Read "$fence
finding
$fence"
printf -- '---\nname: x\n---\ntext\n' > "$T/lint/plugin/agents/empty.md"
printf '## Output\n## Hard rules\n' > "$T/lint/plugin/skills/good/SKILL.md"
printf 'Works in Employer-owned repositories.\n' > "$T/lint/plugin/skills/bad/SKILL.md"
printf '## Your task\n## Hard rules\n' > "$T/lint/bootstrap/commands/good.md"
printf 'text\n' > "$T/lint/bootstrap/commands/bad.md"
echo text > "$T/lint/README.md"
lint; is "$RC" 0 "no arguments"
lint plugin/agents/good.md plugin/skills/good/SKILL.md bootstrap/commands/good.md README.md gone.md
is "$RC" 0 "correct files pass"
has "$OUT" "gone.md: SKIP" "a missing file is skipped"
lint plugin/agents/writes.md; is "$RC" 1 "a critic with the Write tool fails"
has "$OUT" "tools includes Write or Edit" "and says why"
lint plugin/agents/nofence.md; has "$OUT" "requires a fenced output block" "a critic without an output block"
lint plugin/agents/noplaceholder.md; has "$OUT" "at least one {placeholder}" "a critic without a placeholder"
lint plugin/agents/empty.md
for field in description tools model; do has "$OUT" "'$field:' in frontmatter" "missing $field"; done
has "$OUT" "missing '## Protocol'" "missing Protocol section"
has "$OUT" "missing '## Output' or" "missing Output section"
lint plugin/skills/bad/SKILL.md bootstrap/commands/bad.md
has "$OUT" "bad/SKILL.md: FAIL — missing '## Hard rules'" "skill without Hard rules"
has "$OUT" "bad/SKILL.md: FAIL — missing '## Output'" "skill without Output"
has "$OUT" "contains banned term" "banned term in any case"
has "$OUT" "commands/bad.md: FAIL — missing '## Your task'" "command without a task"
has "$OUT" "2 file(s) failed" "failed files are counted"

echo "sweep-worktree.sh"
git init -q --bare "$T/origin.git"
git init -q "$T/repo"
git -C "$T/repo" commit -q --allow-empty -m "chore: start"
git -C "$T/repo" remote add origin "$T/origin.git"
git -C "$T/repo" push -q origin main
sweep() { OUT=$(cd "$T/repo" && bash "$REPO/scripts/sweep-worktree.sh" "$@" 2>&1); RC=$?; }
branch() { git -C "$T/repo" branch --list "sweep/$1-*" --format '%(refname:short)'; }
git -C "$T/repo" commit -q --allow-empty -m "chore: not pushed"
sweep create 7 "  Fix: The  Bug! "
is "$RC" 0 "create"
is "$(printf '%s' "$OUT" | tail -1)" "$T/repo/.sweep/7" "prints the path"
is "$(branch 7)" sweep/7-fix-the-bug "branch name from the title"
is "$(git -C "$T/repo/.sweep/7" rev-parse HEAD)" "$(git -C "$T/repo" rev-parse origin/main)" "starts from origin/main, not from local commits"
sweep create 7 again; is "$RC" 1 "the same ticket twice"
has "$OUT" "cleanup 7" "and names the way out"
echo work > "$T/repo/.sweep/7/new.txt"
sweep cleanup 7
is "$RC" 0 "cleanup"
is "$(branch 7)" "" "removes the branch"
if [ -e "$T/repo/.sweep/7" ]; then fail "removes the worktree"; else ok "removes the worktree"; fi
is "$(git -C "$T/repo" show refs/sweep-abandoned/7:new.txt)" work "keeps uncommitted work, new files included"
sweep create 8 half && git -C "$T/repo" worktree remove --force .sweep/8
sweep cleanup 8; is "$(branch 8)" "" "cleanup after a half-finished one"
sweep cleanup 9; is "$RC" 0 "cleanup of an unknown ticket does nothing"
sweep create 11 "$(printf 'long title %.0s' 1 2 3 4 5 6)"; is "$(branch 11)" sweep/11-long-title-long-title-long-title-long-ti "a long title is cut"
sweep create x title; has "$OUT" "must be numeric" "ticket is not a number"
sweep create 1 '!!!'; has "$OUT" "slug is empty" "title without letters"
sweep create 1; is "$RC" 1 "create without a title"
sweep cleanup; is "$RC" 1 "cleanup without a ticket"
sweep; has "$OUT" "Usage:" "no arguments"
sweep other; has "$OUT" "unknown subcommand 'other'" "unknown command"
git -C "$T/repo" remote set-url origin "$T/gone.git"
sweep create 10 offline; is "$RC" 1 "create refuses when origin cannot be fetched"
is "$(branch 10)" "" "and leaves no branch"

echo "ledger-check.sh"
L="$T/ledger"; mkdir -p "$L/tools/port-run"
cp "$REPO/tools/port-run/ledger-check.sh" "$L/tools/port-run/"
git init -q "$L"
row() { local IFS=$'\t'; printf '%s\n' "$*"; }
ledger() { { row path verdict capability entry_point evidence phase archive_dest; cat; } > "$L/tools/port-run/ledger.tsv"; git -C "$L" add -A; OUT=$(bash "$L/tools/port-run/ledger-check.sh"); RC=$?; }
self() { row tools/port-run/ledger-check.sh KEEP "" "" "" - ""; row tools/port-run/ledger.tsv KEEP "" "" "" - ""; }
ledger < <(self); is "$RC" 0 "every tracked file has a row"
echo x > "$L/new.sh"
ledger < <(self); is "$RC" 1 "a tracked file without a row"
has "$OUT" "no ledger row for tracked path new.sh" "and names it"
ledger < <(self; row new.sh KEEP "" "" "" - ""; row old.sh DROP "" "" "" - "")
has "$OUT" "old.sh left the tree without capability" "a removed file without evidence"
ledger < <(self; row new.sh KEEP "" "" "" - ""; row old.sh PORT does new.sh "tests/gone.sh" - "")
has "$OUT" "evidence names tests/gone.sh, which is not tracked" "evidence that does not exist"

echo "isolated-claude.sh"
# Sourced by other scripts: a wrapper calls one function and prints what it changed.
cat > "$T/iso.sh" <<'WRAP'
set -uo pipefail
. "$1"; shift
"$@"
echo "token=${CLAUDE_CODE_OAUTH_TOKEN:-} home=$HOME config=${CLAUDE_CONFIG_DIR:-}"
WRAP
mkdir -p "$T/keychain" "$T/iso"
printf '#!/bin/sh\n[ "$3" = my-item ] && echo from-keychain\n' > "$T/keychain/security"
chmod +x "$T/keychain/security"
iso() { OUT=$(env -u CLAUDE_CODE_OAUTH_TOKEN "$@" 2>&1); RC=$?; }
lib="$REPO/tools/port-run/lib/isolated-claude.sh"
iso CLAUDE_CODE_OAUTH_TOKEN=given bash "$T/iso.sh" "$lib" iso_require_token
has "$OUT" "token=given" "token from the environment"
iso PATH="$T/keychain:$PATH" MACH_TOKEN_ITEM=my-item bash "$T/iso.sh" "$lib" iso_require_token
has "$OUT" "token=from-keychain" "token from the keychain"
iso PATH="$T/keychain:$PATH" bash "$T/iso.sh" "$lib" iso_require_token
is "$RC" 77 "no token means skipped, not passed"
iso bash "$T/iso.sh" "$lib" iso_home "$T/iso"
has "$OUT" "home=$T/iso/home config=$T/iso/home/.claude" "HOME and the config directory are inside the sandbox"
is "$(GIT_CONFIG_GLOBAL="$T/iso/home/.gitconfig" git config --global user.name)" "mach test" "git identity of the sandbox"
is "$(git config --global user.name)" Test "the real git identity is untouched"
printf 'not json\n{"type":"system","subtype":"other"}\n{"type":"system","subtype":"init","n":1}\n{"type":"system","subtype":"init","n":2}\n' > "$T/stream"
iso bash "$T/iso.sh" "$lib" iso_init "$T/stream"
has "$OUT" '"n": 1' "first init line of a stream"

echo "mini-health.sh"
B="$T/bin"; mkdir -p "$B"
fake() { printf '#!/bin/sh\n%s\n' "$2" > "$B/$1"; chmod +x "$B/$1"; }
for tool in bash sh date tail awk tr head grep jq cat; do ln -sf "$(command -v "$tool")" "$B/$tool"; done
health() { OUT=$(PATH="$B" "$(command -v bash)" "$REPO/bootstrap/scripts/mini-health.sh" 2>&1); RC=$?; }
disk() { fake df "printf 'Filesystem Size Used Avail Use%% Mounted\n/dev/x 1 1 1 $1%% /\n'"; }
fake uname 'echo Darwin'; fake launchctl 'printf "tmux\nplex\ntransmission\ncaffeinate\n"'
fake claude 'echo 9.9'; fake gh 'exit 0'; fake codex 'echo Logged in'; fake timeout 'shift; exec "$@"'
disk 10; echo '{"mcpServers": {"a": {}, "b": {}}}' > "$HOME/.claude.json"
health; is "$RC" 0 "healthy machine"
has "$OUT" "MCP servers configured: 2" "counts the servers"
hasnt "$OUT" "!" "no warning"
rm "$B/timeout"; disk 85; fake launchctl 'echo tmux'; echo '{}' > "$HOME/.claude.json"
health; is "$RC" 2 "more than three warnings"
has "$OUT" "plex not loaded" "agent that is not loaded"
has "$OUT" "85% (approaching limit)" "disk fills up"
has "$OUT" "No MCP servers configured" "no servers"
has "$OUT" "codex auth" "codex without timeout(1)"
disk 95; rm "$B/claude" "$B/codex" "$HOME/.claude.json"; fake gh 'exit 1'; fake uname 'echo Linux'
health; is "$RC" 1 "a failure wins over warnings"
has "$OUT" "95% (critical)" "disk is full"
has "$OUT" "claude binary not found" "no claude"
has "$OUT" "gh auth inactive" "gh is not logged in"
has "$OUT" "codex not installed" "no codex"
has "$OUT" "Not macOS" "other systems skip LaunchAgents"
has "$OUT" "No Claude Code settings file" "no settings"
fake codex 'echo expired'; health; has "$OUT" "codex auth uncertain" "codex is not logged in"

echo "mini-preflight.sh"
# Offline behaviour is in bootstrap/scripts/test-mini-preflight.sh. Here: the machine checks, and the
# "what has piled up" section with a gh that answers.
for tool in git basename find sort sed; do ln -sf "$(command -v "$tool")" "$B/$tool"; done
preflight() { OUT=$(cd "$1" && env "${@:2}" PATH="$B" "$(command -v bash)" "$REPO/bootstrap/scripts/mini-preflight.sh" 2>&1); RC=$?; }
fake security 'case "$1" in list-keychains) echo login.keychain-db ;; unlock-keychain) [ -z "${LOCKED:-}" ] ;; esac'
fake timeout 'shift; exec "$@"'; fake claude 'echo 9.9'; fake codex 'echo Logged in'
fake tailscale 'case "$1" in ip) echo 100.64.0.1 ;; esac'
fake gh 'case "$1 $2" in
  "auth status") ;;
  "api user") echo octocat ;;
  "run list") echo "[{\"workflowName\":\"CI\",\"status\":\"completed\",\"conclusion\":\"failure\",\"createdAt\":\"2026-01-02T00:00:00Z\"},{\"workflowName\":\"CI\",\"status\":\"completed\",\"conclusion\":\"success\",\"createdAt\":\"2026-01-01T00:00:00Z\"},{\"workflowName\":\"Nightly\",\"status\":\"in_progress\",\"conclusion\":\"\",\"createdAt\":\"2026-01-02T00:00:00Z\"}]" ;;
  "issue list") echo "[{\"number\":5,\"title\":\"Surv\\u0007ivors\",\"createdAt\":\"2026-01-01T00:00:00Z\",\"labels\":[{\"name\":\"type:mutation-report\"}]},{\"number\":6,\"title\":\"Plain\",\"createdAt\":\"2026-01-01T00:00:00Z\",\"labels\":[]},{\"number\":8,\"title\":\"Later\",\"createdAt\":\"2026-01-01T00:00:00Z\",\"labels\":[{\"name\":\"type:deferred-review\"}]}]" ;;
  "pr list") echo "[{\"number\":7,\"title\":\"Open \\u001b[31mone\",\"createdAt\":\"2026-01-01T00:00:00Z\"}]" ;;
esac'
touch "$T/age.key"
P="$T/pre"; git init -q "$P"; mkdir -p "$P/session-log"
git -C "$P" commit -q --allow-empty -m "chore: start"
"$B/jq" -rn 'now | strftime("%Y-%m-%d")' > "$T/today"; touch "$P/session-log/$(cat "$T/today").md"
preflight "$P" SOPS_AGE_KEY_FILE="$T/age.key" ANTHROPIC_DEFAULT_SONNET_MODEL=s ANTHROPIC_DEFAULT_OPUS_MODEL=o
is "$RC" 0 "ready machine"
for line in "Keychain unlocked" "gh auth: octocat" "models pinned: sonnet=s opus=o" "IP: 100.64.0.1" "claude: 9.9"; do
    has "$OUT" "$line" "$line"
done
has "$OUT" "($(cat "$T/today"))" "a session today is not a gap"
has "$OUT" "CI: CI: failure (2026-01-02)" "the newest run of a workflow counts"
hasnt "$OUT" "2026-01-01)" "older runs are not shown"
has "$OUT" "CI: Nightly: in_progress" "a running workflow is not red"
has "$OUT" "#5 Survivors" "report issues, without the control characters in a title"
has "$OUT" "#8 Later" "deferred reviews"
hasnt "$OUT" "#6 Plain" "ordinary issues are not listed"
has "$OUT" "#7 Open [31mone" "open pull requests, without the control characters in a title"
fake gh 'case "$1" in auth) ;; *) exit 1 ;; esac'; fake codex 'echo expired'; fake tailscale 'exit 1'
preflight "$P" LOCKED=1; is "$RC" 0 "warnings do not block the session"
has "$OUT" "Keychain locked" "locked keychain"
has "$OUT" "gh run list" "gh without an answer about runs"
has "$OUT" "gh issue list" "about issues"
has "$OUT" "gh pr list" "about pull requests"
rm "$B/timeout"; fake codex 'echo Logged in'; fake security 'exit 1'; rm "$B/claude" "$B/tailscale"
preflight "$P"; is "$RC" 1 "no keychain and no claude block the session"
rm "$B/codex" "$B/jq"; preflight "$P"
has "$OUT" "codex CLI" "no codex"
has "$OUT" "jq" "without jq the section is skipped"

[ "$FAIL" -eq 0 ] && echo "All passed." || echo "$FAIL failed."
exit "$((FAIL > 0))"
