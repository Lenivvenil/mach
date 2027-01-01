# 0009. Feature-branch + PR flow for solo pipeline

* Status: accepted
* Date: 2026-04-23
* Deciders: venil (operator decides; draft by solutions-architect)
* Tags: workflow, governance, process

## Context and Problem Statement

Relates to: #14

The first real run of `/feature` exposed a mismatch between the document and the runtime: `CLAUDE.md` and `.claude/commands/feature.md` declare a PR-based flow (step 11: `gh pr create`), but the actual run committed directly to `main` because the feature branch was never created. `gh pr create` from `main → main` predictably failed. The project is solo dev + AI-assisted pipeline; we need to decide which of the two flows is canonical and align the code/docs with it. The decision is architecturally significant: it changes the Definition of Done (`docs/principles.md#definition-of-done` already assumes a PR), the governance hook (`ADR-0004`), and three runbooks.

## Decision Drivers

* **Document↔runtime consistency.** The DoD, `/feature` and the runbook are already written for the PR flow. Any decision must align all three layers.
* **Reversibility.** How cheap it is to roll back a bad change before it gets into the public history of `main`.
* **Ceremony-per-task cost.** How many steps the human takes for each task. A solo dev is more sensitive to friction than a team.
* **Enforceability of governance.** The hook must block violations deterministically; relying on solo discipline is not sustainable (third directive, `docs/principles.md` §3: automate only low-risk).
* **Readiness to grow to ≥2 contributors.** Changing the flow later costs more than deciding once now.
* **CI cost.** A flow that relies on PR gates requires working CI; without required checks a PR merge turns into a formality.

## Considered Options

* **Option A: main-only commit flow.** `/review` + `/codex-review` are the only gates; after them `git commit` on `main` + `git push`. No feature branch, no PR. The issue is closed by `Closes #NNN` in the commit message.
* **Option B: feature-branch + PR flow (canonical).** A separate branch `feat/<slug>-<issue>` for each task; after `/review`+`/codex-review` — `gh pr create`; auto-merge when CI is green. The currently declared behaviour.
* **Option C: feature-branch + fast-forward merge without PR.** A compromise: a branch is created (reversibility before push + isolated history), but the merge is a local `git merge --ff-only`, without `gh pr create`. The CI gate and PR UI drop out, the history structure stays.

## Decision Outcome

Chosen option: **Option B (feature-branch + PR flow)**. **Reversibility classification: reversible door** — the decision can be walked back to Option A at any time while the project remains solo; it becomes a one-way door at ≥2 contributors (see Re-visit Trigger #1).

Rationale: the project's documented contract (`docs/principles.md` DoD items "CI is green on all required jobs" and "PR body references the issue and ADR"; `CLAUDE.md` hard rule #3 "Cross-ref in PR"; `/feature` step 11; `docs/runbooks/feature-pipeline.md` §10) already assumes the PR flow at three levels. The runtime failure is drift, not a contract error. Aligning the runtime with the document is cheaper than rewriting the document, the DoD and the runbook for Option A, and it keeps readiness for multi-contributor without a migration. Reference to the principles: the fourth directive (`docs/principles.md` §4 "Knowledge in tools, not in memory") — a PR artifact in GitHub is durable knowledge with threaded review, advisor/codex findings are attached to PR comments and outlive the session; the main-only flow loses this layer. The repo's uniqueness ("the project documents and installs itself") reinforces this: the pipeline must be able to produce any artifact, including a PR for itself.

Option A is rejected as a rationalisation of the current runtime failure: "it failed on the PR once, so let's remove the PR". This inverts causality. Option C is rejected as a half-measure — it gives reversibility, but it gives no threaded review, no CI gate, and no artifact for future archaeology; saving 1 step (`gh pr create`) does not justify the loss.

### Positive Consequences

* The runtime is aligned with the contract already written — no retroactive edits to the DoD, `CLAUDE.md` or the runbook.
* Reversibility: a wrong branch can be closed without merging; a bad `main` commit can be rolled back only by force-push or a revert commit (hostile to archaeology).
* Advisor/codex-review findings live on the PR page as threaded comments — durable knowledge, in line with the 4th directive.
* The CI gate fires before anything gets into `main`; `required checks` make the DoD item "CI is green" enforceable rather than aspirational.
* Zero migration cost on the move to ≥2 contributors.

### Negative Consequences

* **+2–3 steps for every task:** `git checkout -b`, `gh pr create`, `gh pr merge`. For a solo dev with 5–10 tasks/week that is 10–30 extra actions; over the long run it creates fatigue and a temptation to cut corners.
* **Requires a change to the governance hook (`ADR-0004`):** add the rule "deny commit when `branch == main`", otherwise the protection is only declarative. The hook amendment is in scope of this PR (#14) — no separate ADR is needed.
* **Requires working CI with required checks.** If there is no CI / it is broken / it is slow, the PR merge degrades into a rubber stamp. CI in the repo is currently in its infancy — a fact that has to be closed in parallel, otherwise the PR flow gives a false sense of safety.
* **Auto-merge on solo Claude Max is ceremonial theatre.** "My own reviewer" through the PR UI is cosplay of a team process; the risk is that the operator starts merging without reading, because "they are my own commits anyway". Mitigation — advisor and codex-review must actually run before merge; if they are skipped, the PR flow loses its meaning.
* **`/implement` must be explicitly taught to create a branch before the first edit.** Forgetting this means reproducing the current bug; enforcement is required (the "not on main" hook catches this after the fact, but an early fail in `/implement` Phase 1 is better).

## Pros and Cons of the Options

### Option A: main-only commit flow

* Good, because of minimal ceremony — 1 command `git commit` instead of 3.
* Good, because there is no dependency on CI/PR UI — works offline.
* Good, because it is honest for solo: no cosplay of "team review".
* Bad, because reversibility is lost — the bad commit is already in public history; revert ≠ never-happened.
* Bad, because it conflicts with the `docs/principles.md` DoD (CI, PR body, Closes, Implements-ADR) — it requires rewriting the DoD, `CLAUDE.md` hard rule #3, `/feature` step 11, `docs/runbooks/feature-pipeline.md` §10, `.github/pull_request_template.md`. The doc-surface impact is considerably larger than "3 files".
* Bad, because the governance hook (`ADR-0004`) relies on `branch` as the source of the issue-ref; when `branch == main` the issue-ref is mandatory **only** in the message — forgetting `#NNN` = hard block, and this will become a frequent block.
* Bad, because advisor/codex findings lose their durable surface (no PR comments) — they remain only in the local Claude session. A regression against the 4th directive.
* Bad, because migration to ≥2 contributors requires a full reversal of the decision.

### Option B: feature-branch + PR flow (chosen)

* Good, reversibility before push + before merge.
* Good, a durable artefact (PR) with threaded review — 4th directive.
* Good, the CI gate is enforceable, not declarative.
* Good, zero rewrite of existing docs (DoD, runbook, `/feature`).
* Good, readiness for multi-contributor without a migration.
* Bad, +2–3 steps per task; solo dev friction.
* Bad, requires amending the hook ("not on main") and teaching `/implement` to create a branch.
* Bad, requires minimally working CI; without it the PR flow is theatre.
* Bad, solo auto-merge = self-review; an explicit guardrail is needed that advisor/codex have run.
* Bad, forge lock-in: `gh pr create`, auto-merge and the PR template tie the pipeline hard to GitHub; migration to GitLab/Gitea/Forgejo will require rewriting commands and runbooks.

### Option C: feature-branch + fast-forward merge without PR

* Good, reversibility before the local merge (the branch can be deleted).
* Good, isolated history until ready.
* Good, saves 2 steps compared to B (no `gh pr create`/`gh pr merge`).
* Good, does not require CI — same as A.
* Bad, loses the durable review artefact — the branch is deleted, there are no comments.
* Bad, no enforceable CI gate — same as A.
* Bad, a hybrid that is harder to document than either of the pure options.
* Bad, still requires the "not on main" hook rule and teaching `/implement` about the branch — the cost of B, the benefit of A.

## Confirmation

Criteria for validating the decision after acceptance:

1. **Runtime match.** The next real run of `/feature <N>` ends with a merged PR, not a commit to `main`. Check: `git log main --first-parent -5` shows merge commits, not direct commits.
2. **Hook enforcement.** Rule 4 is added to `bootstrap/hooks/pre-commit-governance.sh`: `if branch == "main" && msg not matching ^(chore|build):.*\b(bootstrap|initial)\b: deny`. After merge, run `./bootstrap/universal-setup.sh --install` to update the installed hook. Smoke test (as in ADR-0004) with a `main` checkout and a bad input — exit 2.
3. **`/implement` early-fail.** `.claude/commands/implement.md` Phase 1 explicitly includes `git checkout -b feat/<slug>-<issue>` as the first step; if the branch is already `main` — STOP.
4. **Runbook sync.** `docs/runbooks/feature-pipeline.md` §5 (Implementation) mentions branch creation; §10 stays as is.
5. **Ceremony budget.** After 30 days, check the PR-ceremony skip rate. If the skip rate is >20% in a month → see Re-visit Trigger #4.
6. **Forge-abstraction audit.** All GitHub-specific commands (`gh pr create`, `gh pr merge`, `gh pr view`, the PR template) are listed in `docs/runbooks/feature-pipeline.md` §11 "Forge lock-in surface". The goal is that on a future forge migration the replacement scope is known in advance, not discovered through errors.

## Re-visit Trigger

The decision is revisited when at least one of the following holds:

* **Growth to ≥2 contributors.** Options A/C become invalid — Option B is the only option, the ADR is closed as "superseded by reality".
* **CI becomes slower than 60 sec per merge AND <1 revert per month for 3 months in a row.** The PR gate stops paying off — reconsider in favour of C.
* **Claude Code gets native governance for workflow (branch policy in `settings.json`).** The hook rules migrate there, the ADR wording is updated.
* **PR-ceremony skip rate >20% in a month** (the operator commits directly to main, bypassing the pipeline). That means friction really does exceed the value — honestly reconsider in favour of A, without pretending that everything works.
* **Migration from GitHub to another forge.** The lock-in materialises — the ADR is revisited with the new forge's tooling in mind.

## Links

* `0004-governance-via-prehook.md` — governance hook; needs the "deny commit on main" amendment if Option B is accepted.
* `0002-pipeline-over-fanout.md` — single-author pipeline; neither option conflicts, but Option B preserves the invariant "one author per PR".
* `0005-two-voice-review-codex-plus.md` — Claude + Codex review; findings are better off living in PR comments (B) than in an ephemeral session (A/C).
* `../principles.md#definition-of-done` — already assumes the PR flow; Option A requires editing it.
* `../principles.md#what-architecturally-significant-means-the-adr-trigger` — changing the security model/merge process falls under "a constraint that is hard to lift 6 months later".
* `../runbooks/feature-pipeline.md` §10 — must stay as is under B, rewritten under A.
* `.claude/commands/feature.md` step 11 — `gh pr create` stays under B, is removed under A.
* `.claude/commands/implement.md` — Phase 1 gains `git checkout -b` under B/C.
* Issue #14 — acceptance criteria of this ADR.
