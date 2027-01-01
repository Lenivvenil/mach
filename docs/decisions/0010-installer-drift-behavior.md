# 0010. Abort installer on drift unless --force is passed

* Status: accepted
* Date: 2026-04-23
* Deciders: venil
* Tags: installer, contract, idempotency, safety
* Related issue: #26

## Context and Problem Statement

`bootstrap/universal-setup.sh --install` today behaves dishonestly when a file in
`~/.claude/` exists and differs from the repo source: it prints `warn
"... exists, not overwriting; use --force"` and **finishes the install with exit 0**,
leaving the stale file in place. In other words, "the install succeeded" while there is
actual drift — the user sees a green exit, but `~/.claude/` is not in sync with the repo.

This contradicts two explicitly recorded invariants at once:

1. **ADR-0001 Confirmation:** the baseline is confirmed when, on a clean machine,
   `--install` finishes with exit 0 **and** `--check` shows no drift. If
   `--install` silently skips files that differ, then the combination
   "`--install` → 0, `--check` → drift > 0" becomes a normal state and
   baseline-verification loses its meaning.
2. **Principle 1 ("red flags over trade-offs"):** exit 0 with
   unsynchronized files present is masked drift, not a compromise.
3. **ADR-0008 philosophy of honesty:** "The documentation is honest: "Full Disk Access
   cannot be automated" is said explicitly, not hidden behind a script". The installer
   must hold to the same bar — not hide state behind a green exit.

What has to be decided: when `src` and `dst` diverge in `--install` mode without
`--force`, what does the script do? Today's "warn + continue + exit 0" cannot
stay; what replaces it.

**Scope:** this ADR covers only whole-file copy via `copy_file()`
(agents, skills, commands, hooks, scripts, templates). `~/.claude/settings.json`
is patched through a jq-merge — that is a separate semantics (idempotent merge by
keys, not byte-equality), out of scope. If the jq-merge ever starts changing
existing values, that is the subject of a separate ADR.

## Decision Drivers

* Preserve idempotency: identical bytes → silent skip → exit 0
  (this property is already used in the ADR-0001 confirmation and is not up for discussion).
* Do not destroy the operator's local edits without explicit consent
  (Principle 3: destructive actions are in the "with approval" category).
* Support non-interactive mode: the script is called from CI
  (the `baseline-verification` job), the `/bootstrap` slash command, future runbooks.
* The exit code must distinguish "success", "drift needs a decision", "crash".
* Make drift visible. The operator must learn about the divergence on the very first
  install attempt, not on the next explicit `--check`.

## Considered Options

* **Option 0 — Status quo: warn-and-skip, exit 0.** `--install` without `--force`
  prints a warning and moves on. The state under review.
* **Option A — `--force` becomes the default for `--install`.** Any difference
  is silently overwritten by the source. The `--force` flag remains a synonym / no-op
  for compatibility.
* **Option B — Abort-on-drift: exit 3 (or a new exit 4) + diff, if there is no
  `--force`.** On the first divergence found (or after walking the whole
  tree — see the sub-variant below) the script prints a unified diff and exits with
  a non-zero code. To apply — the operator explicitly passes `--force`.
* **Option C — Separate verbs: `--install` only creates what is missing,
  `--update` overwrites what exists.** A divergence in `--install` is no longer
  the script's problem — the problem is that the operator did not call `--update`.

An interactive prompt (y/n per file) was considered and rejected before the vote:
it requires a TTY, breaks the CI `baseline-verification` (ADR-0001) and the `/bootstrap`
automation. If it is ever needed — behind an `--interactive` flag, separately.

## Decision Outcome

Chosen option: **Option B — abort-on-drift with --force escape hatch.**

Rationale:

* Preserves idempotency (identical → exit 0).
* Moves the destructive action into the "with approval" category of Principle 3:
  overwriting local edits requires an explicit `--force` on every run.
* Surfaces drift through a non-zero exit and a diff — the operator learns about the
  divergence at run time, not after the fact.
* Compatible with CI: `baseline-verification` on a clean machine produces no divergence,
  `--install` → 0.
* Easier to roll back than Option A: "accidentally overwrote local edits"
  cannot happen silently.

Option A is rejected as a kind of dishonesty symmetric to the status quo: Status Quo
hides stale files behind a green exit; Option A hides lost local
edits behind a green exit. Both options violate Principle 1.

Option C is rejected as an extension of the public API without sufficient reason:
two verbs instead of one with a flag is extra surface area, and `--update` would
still have to be enriched with drift-detection semantics.

### Implementation sketch (for Option B)

Specifically (not the implementation — the intent that the ADR records):

* `copy_file()` in `--install` mode without `--force` when `cmp -s` → false:
  prints `diff -u dst src`, increments `DRIFT`, **does not terminate the script
  immediately** — continues the walk to show the full list of drift.
* After the final walk: if `DRIFT > 0` — exit 4 (a new code, different
  from "3 = generic error").
* With `--force`: the old behaviour (overwrite).
* The `--force` help text changes from "dangerous" to "required to overwrite existing
  files that differ from the repo source".
* Exit codes are documented in the header comment and in `--help`:
  * 0 — ok (identical everywhere, or overwritten with `--force`)
  * 1 — hardware layer not completed
  * 2 — required dependencies are missing
  * 3 — script/runtime crash
  * 4 — drift detected, `--force` required

### Positive Consequences

* An honest exit code. "Green" means "synchronized", not "I tried".
* The ADR-0001 Confirmation test works predictably again: on a clean machine
  `--install` exits 0, a repeated `--install` exits 0, diverged files are visible.
* The operator does not lose local edits by accident: overwriting requires an explicit
  `--force` with awareness of what exactly will be overwritten (the diff has already been shown).
* CI-friendly: the job fails on drift without a human in the loop.
* Symmetry with `--check`: `--check` prints drift and exits 0 (diagnostic);
  `--install` prints the same drift and exits 4 (actionable) — the same
  signal, different response modes.

### Negative Consequences

* **New users may get exit 4 on the first run** if there is already something in
  `~/.claude/` (for example, a past manual setup, or artifacts of
  another tool that overwrote our files). A runbook item about
  "if you see exit 4 — look through the diff and decide: `--force` or remove the file".
* **Ambiguity on the first migration to this semantics.** Users
  who relied on the old warn-and-skip behaviour and have locally
  modified files in `~/.claude/` will suddenly get exit 4 when the script is updated.
  A migration note in the CHANGELOG + upgrade runbook is required.
* **The new exit code 4** is public API. Any downstream (CI job,
  another script, the `/bootstrap` command) must know about it. A contract change
  → versioning (at minimum a bump in the commit message scope; preferably —
  pin a semver for the script, which does not exist yet).
* **Diff spam for large divergences.** If there is drift in 30 files —
  unified diff * 30 may be unreadable. Mitigation: `head -20` per file,
  as `--check` already does; a final summary "N files differ, run `--check`
  for full diff".
* **The "always succeeds" property is lost.** Scripts / automations that
  ignored the exit code of `--install` on the assumption that "it is always 0 if
  nothing crashes" will break. An explicit message is needed in the PR for issue #26.
* **Does not solve the deeper source-of-truth problem.** If the operator wants
  their local edit in `~/.claude/agents/foo.md` to **live** — there is currently no
  mechanism: the repo always wins. The ADR does not promise to solve this; it honestly
  records "local edits to `~/.claude/` are not supported, the repo is the only
  source of truth; if you want to edit — edit in the repo and run `--install`".
* **Reversibility:** rollback requires reverting exit-code-4 semantics in `universal-setup.sh`, updating any CI jobs that check the installer exit code, and communicating the change to operators; estimated effort: low (single-file change, no data migration).

## Confirmation

On `main` after this ADR and the implementation are merged:

1. On a clean machine after the hardware runbook: `--install` → exit 0, `--check` →
   exit 0, no drift. (the same criterion as in ADR-0001)
2. Modify `~/.claude/agents/adr-reviewer.md` by hand (add a space),
   run `--install`: exit 4, the diff is visible, the file is not overwritten.
3. Repeat (2) with `--force`: exit 0, the file is overwritten.
4. `--check` after (3): exit 0, no drift.
5. Modify `~/.claude/settings.json` through a jq-merge (add a key
   that already exists in the target configuration): `--install` stays idempotent,
   exit 0 (confirms that the jq-merge path does not trigger exit 4).

An integration test is added to the same `baseline-verification` CI job.
Before merging, check that the CI job treats any non-zero exit as a failure
(otherwise exit 4 is ignored and the smoke test drives a false green).

**Note (2026-04-24):** `baseline-verification` CI job does not yet exist in `.github/workflows/`. Confirmation items 1–4 above are verified locally only. Creating the CI job is tracked separately.

## Re-visit Trigger

* A requirement appears to support local edits to `~/.claude/` as first
  class (for example, per-user overrides without forking the repo). Then — a new ADR on
  merge-strategy / layered config.
* An `--interactive` mode appears (rejected right now); if it goes in —
  revisit the exit code matrix.
* A move to a declarative setup (a yaml manifest of `~/.claude/` contents) —
  see the ADR-0008 re-visit trigger; then the `--install` semantics goes away entirely.
* If exit code 4 starts to conflict with a convention of some external
  tool embedded in the pipeline.

## Links

* `docs/decisions/0001-baseline-state-at-takeover.md` — the Confirmation clause
  that this ADR strengthens.
* `docs/decisions/0008-hardware-universal-split.md` — philosophy of honesty
  over hidden automation.
* `docs/principles.md#four-directives` — Principle 1 (red flags),
  Principle 3 (automate only low-risk).
* `docs/principles.md#what-architecturally-significant-means-the-adr-trigger` — the "public
  API" criterion and "a constraint that is hard to lift 6 months later".
* GitHub issue #26 — the original problem statement.
* `bootstrap/universal-setup.sh` — `copy_file()` function, exit code header.
