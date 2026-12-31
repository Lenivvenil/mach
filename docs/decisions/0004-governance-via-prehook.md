# 0004. Enforce commit governance via PreToolUse hook with absolute path

* Status: accepted
* Date: 2026-04-21
* Deciders: venil
* Tags: governance, security, hooks

## Context and Problem Statement

The fourth directive of `docs/principles.md` is "automate only low-risk". A commit to the main branch with a wrong message or without an issue ref is a high-risk event: it damages traceability, breaks release-please/changelog, and makes archaeology harder 6 months later. We need a mechanism that cannot be bypassed by accident.

## Decision Drivers

* Human memory is unreliable under pressure — people forget to add `#NNN` when they are in a hurry.
* Claude under `autoMode` will commit whatever the human gives it; if the human was not watching — a plain bad commit.
* Determinism matters more than intelligence: "the commit matches the CC regex" is yes/no, not an interpretation.
* The smoke test showed a false-positive pass (the PreToolUse hook with a tilde in the path did not run, but Claude did not commit anything bad) — so a check with a deliberately bad input is needed.

## Considered Options

* **Option A: Rely on Claude to follow `CLAUDE.md` without enforcement.** Trust in instruction-following.
* **Option B: PreToolUse hook on the `Bash` matcher that checks every `git commit`.** Jettisoning a bad commit by returning `{"hookSpecificOutput": {"permissionDecision": "deny"}}`.
* **Option C: Git-level `commit-msg` hook via `core.hooksPath`.** Also works for a direct `git commit` from the terminal that bypasses Claude.
* **Option D: Both: B + C.** Double protection.

## Decision Outcome

Chosen option: **Option B as phase 1, Option D as target state**. The PreToolUse hook (B) covers 95% of cases — commits go through Claude. The git-level hook (C) is added after the workflow has stabilised — it is more invasive (requires `core.hooksPath` in every repo) and may interfere in unexpected ways. Option A is rejected: the smoke test showed that Claude wrote good commits correctly not because of CLAUDE.md but by chance. Without enforcement a false-positive conclusion is inevitable.

Critical: **the path in settings.json must be absolute** (`/Users/venil/.claude/hooks/pre-commit-governance.sh`), not with a tilde. Claude Code passes `command` directly to exec, without shell expansion — the tilde stays literal and the hook fails silently (exit 0 without blocking).

### Positive Consequences

* A bad commit through Claude is blocked deterministically.
* The rules (CC prefix, issue-ref, ADR-ref) are visible in one file — easy to audit.
* `disableBypassPermissionsMode=true` does not allow a bypass even with `--dangerously-skip-permissions`.

### Negative Consequences

* Does not cover a direct `git commit` from the terminal — a known gap until phase 2 (C).
* False positives: rare valid commits (for example, an urgent hotfix without an issue) are blocked. Escape valve — temporarily comment out the hook.
* Debugging is harder: if the hook is broken, Claude sees `exit 2` in the logs without stderr going directly to the user.
* Diagnosis requires a manual smoke test with a bad input — happy path verification cannot be trusted.

## Confirmation

Smoke test with a deliberately bad input:

\`\`\`bash
echo '{"tool_input":{"command":"git commit -m \"bad msg\""},"cwd":"'"$PWD"'"}' \
  | /Users/venil/.claude/hooks/pre-commit-governance.sh; echo "exit=$?"
# exit=2 — hook works
# exit=0 — hook is broken
\`\`\`

Added as a check to the `mini-health` script. Runs once a week as part of `/project-health`.

## Re-visit Trigger

* Claude Code gets native governance (commit-templates, validation rules in `settings.json`). Then the hook becomes a fallback.
* The number of false-positive blocks is > 2-3 per 100 commits — the rules are too strict.
* A move to team work with >1 person — phase 2 (D) becomes mandatory to protect against non-Claude commits.

## Links

* Hook code: `bootstrap/hooks/pre-commit-governance.sh`
* Diagnostics: `mini-enterprise-workflow-state.md §5.1` (tilde expansion gotcha from project knowledge)
* `../principles.md#definition-of-done`
