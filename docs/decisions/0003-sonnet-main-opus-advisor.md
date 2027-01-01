# 0003. Sonnet 4.6 main loop with Opus 4.7 advisor

* Status: accepted
* Date: 2026-04-21
* Deciders: venil
* Tags: orchestration, cost, performance

## Context and Problem Statement

The Claude Max plan has a weekly Opus cap. With the main loop on Opus 4.7, a typical session with 200k of context eats the cap in a few tasks and leaves days without Opus. We need a mode in which Opus deep thinking is applied only where it is needed and everything else runs on Sonnet.

## Decision Drivers

* The weekly Opus cap is a scarce resource; the cost of a miss is high (a day without Opus during important architecture work).
* Sonnet 4.6 is snappier on dozens of tool calls per task — for mechanical work it is faster per call.
* Opus 4.7 is "effort-calibrated" — at low effort it may under-think; on an explicit advisor call it engages fully.
* Advisor pattern (April 9 2026) — server-side sub-inference in the same session, without a lossy brief.

## Considered Options

* **Option A: Main loop on Opus 4.7.** Maximum quality, minimum tooling.
* **Option B: Main loop on Sonnet 4.6, Opus 4.7 is called through `/advisor` on hard steps.**
* **Option C: Main loop on Haiku 4.5 + Opus advisor.** BrowseComp SWE-bench on Haiku+advisor: 19.7 → 41.2. Maximum savings.
* **Option D: Context-aware: start with Sonnet, switch to Opus when a complexity heuristic fires.**

## Decision Outcome

Chosen option: **Option B**. Main Sonnet + advisor Opus is a 10-50× reduction in Opus consumption per session while keeping quality on hard steps. Haiku+advisor (C) saves more, but Haiku is weaker at multi-file navigation, which is critical when working through MCP (Serena, GitHub). Option D (dynamic switching) is not natively supported by Claude Code; trying to imitate it through subshells breaks session state.

### Positive Consequences

* The Opus weekly cap lasts for ~10× more tasks.
* Sonnet is faster on tool-heavy work (dozens of reads and greps).
* The advisor is called deterministically twice per non-trivial task (before the work and before declared done) — protection against under-thinking.

### Negative Consequences

* There is a risk that advisor Opus tokens are billed against the same weekly cap (not publicly confirmed by Anthropic). Empirical verification is needed in the first 48 hours of work.
* On the simplest tasks the advisor is overhead; a "do not call it for trivial work" rule is needed.
* Sonnet 4.6 may make a decision that Opus 4.7 would not have made — the boundary between a "trivial" task and one that "needs the advisor" is vague.

## Confirmation

After 48 hours of typical load:

* `/usage` shows that <50% of the Opus weekly bucket is spent (previously >80%).
* The number of advisor calls in the session log is in the range 1-4 per feature, as prescribed by `CLAUDE.md`.
* If advisor Opus tokens are billed against the weekly cap — calculate a new budget and document it in an ADR update.

## Re-visit Trigger

* Anthropic publishes official guidance on advisor billing (confirms or refutes that it counts against the weekly cap).
* The release of Opus 5 or Sonnet 5 changes the soft/hard capability boundary.
* The release of a model that combines Sonnet speed and Opus depth.
* The introduction of a Claude-Enterprise plan with per-model quotas instead of a combined cap.

## Links

* `0002-pipeline-over-fanout.md` — the advisor as a replacement for fan-out
* Anthropic advisor launch blog (April 9 2026)
* SWE-bench Multilingual delta report (+2.7 pp)
