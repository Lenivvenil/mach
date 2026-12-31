# 0030. Use external bash process as sprint orchestrator over `/feature`

* Status: proposed (frozen 2026-06-10 — parked until digest-driven need; spike #227 closed as parked, see #255)
* Superseded-by: ~
* Date: 2026-05-10
* Deciders: Venil (operator)
* Tags: pipeline, orchestration, automation

## Context and Problem Statement

The operator starts the current feature pipeline (`/feature <issue>`) for one ticket at a time. When N tickets are waiting in the Sprint column, the operator has to repeat the same sequence by hand, and this is a bottleneck for the autonomous backlog sweep (#44 Phase-0). A mechanism is needed that goes through the whole Sprint status in a row without modifying the existing pipeline and without losing per-ticket isolation; the decision is architecturally significant because it fixes the contract between the external orchestrator and Claude Code as a runtime, chooses the source of truth for progress and defines the escalation boundary.

## Decision Drivers

* The pipeline must stay unchanged. Adding the autonomous sweep must not require editing `/feature`, `/plan`, `/implement` or any existing skill; otherwise it violates Principle 2 (Claude is a critic, not an executor: a "one ticket" skill does not turn into a multi-issue executor)
* GitHub is the source of truth: the Sprint status, the fact that a ticket is completed and the escalation state must be verifiable through the `gh` API, not through session state or `.sprint-state` alone (Principle 7: the vendor is a consumable, the artifact is readable without the orchestrator)
* Per-ticket isolation: the context of ticket N must not leak into ticket N+1. Every Claude Code session is isolated by its own context window, which makes the contract "one ticket, one session" deterministic
* Deterministic post-verification: the success of a sweep is checked by an observable fact in the repo/GitHub (the PR exists, the issue is closed, the `needs-human` label is set), not by trusting the stdout of Claude Code (Principle 3: deterministic tooling first)
* Continuity contract: if the sweep fails midway, the operator must be able to open the repo and continue by hand from the point where it stopped without questioning an LLM (Principle 9)

## Considered Options

* **Option A.** Headless-step-per-call: one `claude -p` call per pipeline stage (plan, implement, qa, review) with context reconstructed between calls
* **Option B.** A `/sprint` slash command inside one live Claude Code session, looping over all Sprint tickets within one context window
* **Option C.** Orchestrator inside `/feature`: modify `/feature` so that it discovers and processes all Sprint tickets itself
* **Option D.** An external bash process `bootstrap/scripts/sprint.sh`, one Claude Code session per ticket via `claude -p "/feature <issue>"`, deterministic post-verification of facts in the repo/GitHub, a closed list of escalation triggers (chosen)

## Decision Outcome

Chosen option: **Option D**, because it closes all five drivers with one external process and not a single modification of the existing pipeline. The sprint orchestrator lives as `bootstrap/scripts/sprint.sh` outside Claude Code. This applies Principle 2: the `/feature` skill remains a single-issue orchestrator, and the multi-issue logic is moved to where it can be implemented in bash + `gh` without an LLM. GitHub remains the source of truth (Principle 7): sweep progress is read through `gh issue list --label sprint`, `gh pr list`, `gh issue view --json labels`; the local `.sprint-state` is only a cache for restart recovery, not canonical state. Per-ticket isolation is achieved because every iteration of the bash loop spawns a new `claude -p` process, which starts with a clean context window. This is a natural property of a headless call, not separate logic. Deterministic post-verification (Principle 3) is implemented with bash functions: after every `claude -p` the orchestrator checks against facts, not stdout: `gh pr view <N>`, `gh issue view <N> --json state,labels`. Continuity (Principle 9): at any moment the operator can read `.sprint-state` (plain JSON) or the GitHub labels and continue without an LLM. The alternatives are rejected for the specific reasons below.

### Positive Consequences

* The pipeline is not modified at any point: `/feature`, `/plan`, `/implement` and all agents stay single-issue by contract, which conforms to Principle 2 and creates no regression in the existing flow
* GitHub is preserved as the source of truth: sweep progress is read through `gh` without `sprint.sh` and without the local state file; Principle 7 is satisfied
* Per-ticket isolation comes for free: every `claude -p` session starts with a clean context window, so context bleed between tickets is impossible by construction
* The operator can inspect any ticket mid-sweep by reading GitHub: no opaque session state, no "have to wait until it finishes to see the progress"

### Negative Consequences

* A local `.sprint-state` file is needed for restart recovery. It is not a GitHub artifact, and it is a potential source of drift between the local cache and the canonical GitHub picture
* Dependence on the JSON output format of the Claude Code CLI: if Anthropic changes the shape of the stream, `sprint.sh` breaks; parsing is a known point of fragility
* Every ticket spawns a full Claude Code session, so there is cold-start overhead per ticket (token cost, latency of loading CLAUDE.md, rereading the context); 10 tickets = 10 cold starts
* There is no GitHub-side audit trail: which tickets exactly were processed in a given sweep is known only to the local `.sprint-state`; if the machine dies mid-sweep before the promotion markers are committed, the history of the sweep is lost
* Retirement cost is minimal: delete `bootstrap/scripts/sprint.sh`, delete `.sprint-state`, go back to running `/feature <issue>` by hand. There is no schema migration, no GitHub state cleanup, no pipeline modification

## Pros and Cons of the Options

### Option A — Headless-step-per-call

* Good, because stages are trivially parallelizable across tickets: `plan` for ticket 1 can run at the same time as `implement` for ticket 2
* Good, because the failure scope narrows to one stage, not one ticket: a fail in `qa` does not lose the work of `plan` and `implement`
* Bad, because state has to be reconstructed between calls: every `claude -p` starts with an empty context, while pipeline stages accumulate context within the session (implement reads the plan, review reads the qa report); reconstruction = duplicating the logic of `/feature` outside
* Bad, because context window continuity is lost: `/feature` is designed for single-session orchestration; cutting it into stages = rewriting the skill's contract
* Bad, because `/feature` is not documented as stage-resumable: there is no API "run step 4 given that steps 1-3 are already done"; for headless-step-per-call this API would have to be invented

### Option B — `/sprint` slash command in one live session

* Good, because there is no new artifact outside Claude Code: a single entry point, the operator does not learn yet another tool
* Good, because the operator visually stays in the loop and sees the progress in the same session where they started it
* Bad, because one live session has a fixed context window: after several tickets the window fills up and the quality of subsequent decisions degrades, which directly violates the driver "per-ticket isolation"
* Bad, because the context of ticket N leaks into ticket N+1: this is not a bug, it is a property of single-session work; there is no way to "forget" a ticket without killing the session
* Bad, because the operator cannot intervene between tickets without interrupting the whole session: there is no natural checkpoint

### Option C — Orchestrator inside `/feature`

* Good, because there is no new command surface: both the operator and the documentation already know `/feature`
* Good, because there is no new artifact (`sprint.sh`) to maintain
* Bad, because it violates Principle 2: the skill turns from a critic-orchestrator into an executor that decides by itself which tickets to take
* Bad, because `/feature` is contracted as a single-issue orchestrator: a multi-issue mode changes its contract, which breaks backward compatibility for all existing call scenarios
* Bad, because an internal loop in an LLM session reproduces the same problem as Option B: context bleed between iterations is inevitable because they share one context window

### Option D — External bash process `bootstrap/scripts/sprint.sh` (chosen)

* Good, because the pipeline is unchanged: one place of addition (`bootstrap/scripts/sprint.sh`), zero touchpoints in `/feature` and the stages
* Good, because per-ticket isolation is free: every `claude -p` is a separate process with a clean context
* Good, because post-verification is deterministic: bash + `gh` API + `git` without a single LLM token; Principle 3 is satisfied
* Good, because it is GitHub-readable: the operator opens the Projects board or `gh issue list` and sees the real state without `sprint.sh`
* Bad, because `.sprint-state` is needed for restart recovery and exists only locally: desynchronization with GitHub is possible
* Bad, because of the dependence on the `claude -p --output-format stream-json` format: if Anthropic changes the schema, `sprint.sh` breaks silently (there is no schema validation)
* Bad, because of the cold-start overhead per ticket: N tickets = N full loads of CLAUDE.md/AGENTS.md/MCP

## Confirmation

Before merging the `sprint.sh` implementation: a dry run against a fixture sprint of 3 tickets with terminal states known in advance (one merged, one escalated, one failed). After running `sprint.sh --dry-run`, post-verification must match the expectations: for merged, a closed PR with `Closes #N` in main; for escalated, an issue with the `needs-human` label and a comment with the reason; for failed, an entry in `.sprint-state` with `state: failed` and the error text. A mismatch on even one ticket blocks the merge of `sprint.sh` into main. The fixture is stored in `bootstrap/tests/fixtures/sprint-orchestrator/`.

## Re-visit Trigger

Revisit the decision when at least one of these holds: (a) all Phase-0 conditions from epic #44 are closed AND the first real sweep escalates more than 30% of tickets to `needs-human`: this means that either the pipeline cannot cope autonomously or the escalation boundary is chosen in the wrong place, and the sprint orchestrator contract has to be redesigned; (b) the JSON output format of `claude -p` changes (new fields, removed fields, a different stream shape): this invalidates the parsing in `sprint.sh` and requires either rewriting the parser or changing the approach (for example, to an event bus instead of parsing stdout). The 30% threshold is a two- to threefold margin over the expected baseline of 5-10% (Principle 8).

## Links

* Closes #221
* Blocks: design doc issue #230 (`docs/architecture/sprint-orchestrator.md`, forthcoming)
* Related: `docs/runbooks/feature-pipeline.md`
* Related: `docs/architecture/sprint-orchestrator.md` (forthcoming, see #230)
* Related: Epic #44 (Autonomous Backlog Sweep — Phase-0 conditions must be met before `sprint.sh` implementation)
* Related: #80 (per-ticket git worktree isolation — Phase-0 condition)
* Related: #81 (verify script side-effects — Phase-0 condition)
* Related: `docs/principles.md` (Principles 2, 3, 7, 8, 9)
