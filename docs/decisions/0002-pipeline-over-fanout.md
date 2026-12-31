# 0002. Pipeline over fan-out for feature work

* Status: accepted
* Date: 2026-04-21
* Deciders: venil
* Tags: orchestration, agents, workflow
* Supersedes: Section F of `claude-multiagent-setup.md` (three-subagent fan-out pattern)

## Context and Problem Statement

The early multi-agent guide proposed fanning feature work out to subagents (`planner`, `coder`, `tester`), sharing context through compressed briefs. Experience and Anthropic research (advisor launch, April 9 2026) showed that for substantive code fan-out gives a locally correct, globally inadequate result because of the lossy brief. We need a solution that preserves context integrity on substantive tasks.

## Decision Drivers

* Context non-fungibility: the thousand micro-decisions that the main loop accumulates (files in neighbouring packages, style, dead branches) cannot be passed on in a one-paragraph brief.
* SWE-bench Multilingual: advisor gives +2.7 pp, fan-out on complex tasks is a regression (Anthropic blog, April 9 2026).
* Single-author responsibility: three authors inside one feature blur responsibility for the code.
* Weekly Opus cap on Claude Max: fan-out requires many Opus inferences for each subagent.

## Considered Options

* **Option A: Keep fan-out.** Three subagents per feature, each in its own context. Coordination through a shared plan.
* **Option B: Pipeline with a single author + advisor + read-only critics.** Linear sequence `/plan → /adr? → /implement → /review → /codex-review`. Subagents are only read-only critics, invoked selectively.
* **Option C: Hybrid: pipeline for features, fan-out for refactor/rename.** A formalised rule for when fan-out is allowed.

## Decision Outcome

Chosen option: **Option C**, because (B) as the default + (A) as a narrow exception cover the whole real workload without losing context integrity where it matters. `docs/principles.md` forbids fan-out for feature work; `CLAUDE.md` explicitly lists the allowed cases (a rename across 200 files, a migration of 50 imports, templating tests from a schema). Every fan-out is a deliberate exception, not the default.

### Positive Consequences

* One author per feature = one person responsible.
* The advisor delegates "think deeper" without losing context (server-side sub-inference).
* Opus tokens are spent at ~2-3k per task instead of 200k — consumption against the weekly cap drops 10-50×.
* Critics are specialised and read-only — lower risk of "an agent colleague broke everything".

### Negative Consequences

* The apparent parallelism is lost — a task runs linearly.
* Invocation overhead on slash commands — stages cannot be "skipped through".
* Discipline is required: the impulse "let a subagent quickly write a side module" is suppressed.
* The fan-out rules (what is embarrassingly parallel and what is not) require judgement — there is a risk of abuse.

## Pros and Cons of the Options

### Option A: Pure fan-out

* Good, because of the perceived parallelism.
* Good, because there is less master-agent burn on trivial parts.
* Bad, because lossy brief → globally incoherent code.
* Bad, because three Opus context windows instead of one → more expensive.
* Bad, because responsibility in the PR is blurred.

### Option B: Pure pipeline

* Good, full context preservation.
* Good, a deterministic sequence — easy to audit.
* Bad, tasks that really are embarrassingly parallel (rename, migration) become slow.
* Bad, underuses Claude Code's ability to work with the Task tool.

### Option C: Hybrid (chosen)

* Good, covers both types of workload with the correct method.
* Good, the "when to fan out" rule is documented and verifiable.
* Bad, requires judgement at the boundary; a potential weak spot.
* Bad, doubles the amount of documentation (two runbooks instead of one).

## Confirmation

Criterion: over 30 days of real work in the project, the number of fan-out cases is ≤ 10% of all feature tasks, and every fan-out comes with a comment in plan.md on why it is allowed. Reviewed through `/project-health` once a week.

## Re-visit Trigger

* Anthropic releases an official multi-agent primitive with guaranteed context preservation (for example, shared session state between subagents).
* The metric shows regular violations (>20% of tasks go through fan-out) — that means the rule is impractical.
* A team of >3 people is introduced — then parallelism across people replaces parallelism across agents.

## Links

* `0003-sonnet-main-opus-advisor.md` — how exactly the advisor fits into the pipeline
* `0007-read-only-critic-agents.md` — why agents are read-only
* `../runbooks/feature-pipeline.md` — the pipeline in practice
* Anthropic advisor launch blog, April 9 2026
