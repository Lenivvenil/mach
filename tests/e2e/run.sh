#!/usr/bin/env bash
# tests/e2e/run.sh — deploy the harness into a new project and use it, with the real Claude Code.
#
# setup/harness apply registers the plugin through the real `claude` command. Then Claude Code runs
# `git commit` in the project and the plugin's hook judges it. The model is replaced by a local stub
# (stub_api.py), so the test needs no account, no key and no network, and gives the same result
# every time. What only a real model can show (does Claude deploy the harness by itself when asked)
# is in tests/acceptance/deploy-bare.sh.
#
# HOME is a temp directory. Nothing outside it is written. KEEP=1 keeps it.
# Exit: 0 pass · 1 fail · 2 claude, jq or python3 is not installed.
set -uo pipefail
export PYTHONDONTWRITEBYTECODE=1

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
for tool in claude jq python3 git; do
    command -v "$tool" >/dev/null || { echo "e2e: $tool not found" >&2; exit 2; }
done
# Outside the repository, so that Claude Code does not load the AGENTS.md of this repository.
T=$(mktemp -d "${TMPDIR:-/tmp}/mach-e2e.XXXXXX") && T=$(cd "$T" && pwd -P) || exit 1
STUB=""
trap '[ -z "$STUB" ] || kill "$STUB" 2>/dev/null; [ -n "${KEEP:-}" ] || rm -rf "$T"' EXIT
FAIL=0
ok() { echo "  ok   $*"; }
fail() { echo "  FAIL $*"; FAIL=$((FAIL + 1)); }
is() { if [ "$1" = "$2" ]; then ok "$3"; else fail "$3 — got '$1', expected '$2'"; fi; }

mkdir -p "$T/home" "$T/project" "$T/sibling"
python3 "$REPO/tests/e2e/stub_api.py" "$T" & STUB=$!
for _ in $(seq 50); do [ -s "$T/port" ] && break; sleep 0.1; done
[ -s "$T/port" ] || { echo "  FAIL the stub API did not start"; exit 1; }

# env -i: neither the login nor the settings of the person who runs the test reach Claude Code.
clean() {
    env -i PATH="$PATH" HOME="$T/home" TERM=dumb \
        ANTHROPIC_BASE_URL="http://127.0.0.1:$(cat "$T/port")" ANTHROPIC_API_KEY=stub \
        DISABLE_AUTOUPDATER=1 CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1 "$@"
}
session() {  # session <dir> <command that the stub makes Claude run> <transcript>
    (cd "$1" && clean timeout 120 claude -p "RUN<<$2>>" --output-format stream-json --verbose \
        --allowedTools "Bash(git commit:*)" < /dev/null > "$3" 2> "$3.err")
}
loaded() { jq -e 'select(.subtype == "init") | [.plugins[]?.source] | any(startswith("mach@"))' "$1" >/dev/null; }
commits() { git -C "$1" rev-list --count HEAD; }
files() { (cd "$1" && find . -path ./.git -prune -o -print | sort; cat .git/info/exclude); }

for p in project sibling; do
    clean git -C "$T/$p" init -q
    clean git -C "$T/$p" config user.name Test
    clean git -C "$T/$p" config user.email test@example.invalid
    clean git -C "$T/$p" commit -q --allow-empty -m "chore: start"
done
files "$T/project" > "$T/before"

echo "deploy"
clean "$REPO/setup/harness" apply --project "$T/project" > "$T/apply.out" 2>&1; is "$?" 0 "apply succeeds"
clean "$REPO/setup/harness" verify --project "$T/project" > "$T/verify.out" 2>&1
if grep -q '^- plugin: mach@mach enabled for this project only' "$T/verify.out"; then ok "verify finds the plugin"
else fail "verify does not find the plugin: $(cat "$T/verify.out")"; fi

echo "use"
session "$T/project" "git commit --allow-empty -m 'bad subject'" "$T/bad.jsonl"
if loaded "$T/bad.jsonl"; then ok "Claude Code loads the plugin in the project"; else fail "plugin not loaded"; fi
is "$(commits "$T/project")" 1 "a commit with a bad subject is blocked"
if grep -q 'mach: commit subject is not Conventional Commits' "$T/bad.jsonl"; then ok "Claude is told why"
else fail "the reason of the hook is not in the session"; fi
session "$T/project" "git commit --allow-empty -m 'feat: good subject'" "$T/good.jsonl"
is "$(commits "$T/project")" 2 "a commit with a good subject goes through"

echo "configure"
mkdir -p "$T/project/.claude"
echo '{"schema_version": 1, "commit": {"types": ["ticket"]}}' > "$T/project/.claude/mach.json"
session "$T/project" "git commit --allow-empty -m 'ticket: own type'" "$T/own.jsonl"
is "$(commits "$T/project")" 3 "a commit type from .claude/mach.json is accepted"
session "$T/project" "git commit --allow-empty -m 'feat: not in the list'" "$T/own2.jsonl"
is "$(commits "$T/project")" 3 "a type that the project does not list is blocked"
if grep -q 'types ticket. Got' "$T/own2.jsonl"; then ok "with the types of the project in the reason"
else fail "the reason of the hook is not in the session"; fi
rm "$T/project/.claude/mach.json"

echo "other projects"
session "$T/sibling" "git commit --allow-empty -m 'bad subject'" "$T/sibling.jsonl"
if loaded "$T/sibling.jsonl"; then fail "the plugin is loaded in a sibling project"; else ok "not loaded in a sibling project"; fi
is "$(commits "$T/sibling")" 2 "the sibling commits as before"

echo "remove"
clean "$REPO/setup/harness" uninstall --project "$T/project" > "$T/uninstall.out" 2>&1; is "$?" 0 "uninstall succeeds"
files "$T/project" > "$T/after"
if cmp -s "$T/before" "$T/after"; then ok "the project is as it was"
else fail "the project differs: $(diff "$T/before" "$T/after" | tr '\n' ' ')"; fi
session "$T/project" "git commit --allow-empty -m 'bad subject'" "$T/gone.jsonl"
is "$(commits "$T/project")" 4 "the hook is gone"

[ "$FAIL" -eq 0 ] && echo "All passed." || echo "$FAIL failed."
exit "$((FAIL > 0))"
