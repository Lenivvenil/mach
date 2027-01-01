# 0029. Adopt nine-principle hardened revision of docs/principles.md

* Status: accepted
* Superseded-by: ~
* Supersedes: docs/decisions/0021-adopt-nine-principle-hardened-revision.md (earlier draft instrument of the same decision; duplicate publication resolved 2026-06-10)
* Date: 2026-05-07
* Deciders: Venil (operator)
* Tags: governance, principles, pipeline

## Context and Problem Statement

On 2026-04-29 an interview with research-Claude was held about the state of the pipeline. The interview exposed three structural gaps: (1) the existing four principles did not name the lazy-by-default behaviour of LLMs as an explicit threat, so gates turned green while quality sagged with no record of it; (2) there was no principle that blocks vendor lock-in or obliges the work to continue without an LLM; (3) the boundary "build for 2-3×, not for 1000×" was not recorded anywhere, which opened the way to overengineering under the guise of "reliability". The trigger is not the chronology. It is that three classes of violations were already happening with no instrument for naming them.

## Decision Drivers

* Lazy detection must be a first-class engineering task, not a hope that the operator stays attentive during the session. Without a principle there is no mechanism for recording it in `docs/anti-patterns.md`
* The pipeline must be reproducible without Claude Code, without GitHub, without the internet. The continuity contract is needed as a principle, otherwise it remains a good intention
* A vendor tool (Claude Code, GitHub, Cursor) is a consumable; all artifacts must be readable with plain text + git + bash. Without a principle this is a test without a grade
* Overengineering is a failure mode just like tech debt; the "2-3×" boundary must be a named constraint, not intuition
* The existing P1–P4 were worded softly ("red flags", "pedantic partner"), so vagueness violated Principle 1 in the principles themselves

## Considered Options

* **Option A.** Keep the four principles, add separate norms to the runbooks and operational rules
* **Option B.** Adopt the nine-principle revision in-place: harden P1–P4, keep P5–P6, add P7–P9 (chosen)
* **Option C.** Split into two documents: immutable core principles + mutable operational norms (2-tier)

## Decision Outcome

Chosen option: **Option B**, because it addresses all five drivers in one contract and does not create a new surface for desynchronization. Principles 1–4 are hardened into categorical prohibitions instead of guidelines. This applies P1 itself ("vagueness is a violation") to the principles document. Three new principles (P7: open format; P8: antifragility by domain; P9: takeover contract) close exactly the three structural gaps that the interview revealed. Both alternative options left the gaps open: Option A spread the contract over several files, violating P4 (knowledge lives in the repo); Option C added a document without need, which violates P8 (a 2-3× margin, not overengineering). The decision refers to P4 (`docs/principles.md` is the only source of truth for the project contract).

### Positive Consequences

* Lazy detection gets a named principle (P2, P3) and a direct road to `docs/anti-patterns.md`; every time the operator catches laziness, the entry goes into the file and is not lost between sessions
* The continuity contract (P9) describes exactly three hand-off levels, so the operator can continue the work without an LLM from the point where it stopped
* Vendor independence (P7) brings a new test: "a machine without Claude Code, without `gh`, only git+text+bash" becomes mandatory when choosing any tool

### Negative Consequences

* Nine principles are harder to keep in your head than four. The entry barrier for a newcomer has risen; the P4 "one-hour test" now covers nine items
* P8 (antifragility by domain) requires stating the domain level explicitly before every decision on the depth of checks. This is an additional artifact for every ADR and for the DoD
* P9 (takeover contract) materializes STATE.md and the session log as mandatory artifacts of every session. This is additional work that the old pipeline did not have
* The Definition of Done derived from the principles has grown from 10 to 14 items: more checkboxes, more surface for a compliance gap

## Pros and Cons of the Options

### Option A — Keep the four principles, extend the runbooks

* Good, because the threshold for the change is low: the existing contract does not break
* Good, because operational norms can be updated independently of the principles
* Bad, because lazy detection is still not named as a principle: there is no mechanism for `docs/anti-patterns.md` accumulation
* Bad, because continuity and vendor independence stay in runbooks, not in the contract, which violates P4 (knowledge lives in the repo)
* Bad, because "red flags" and "pedantic partner" are soft wordings that themselves violate P1

### Option B — Nine-principle revision in-place (chosen)

* Good, because there is a single contract document with no desynchronization between principles and norms
* Good, because P1–P4 are hardened into prohibitions: the document conforms to itself
* Good, because P7–P9 close the three structural gaps in one PR
* Bad, because the entry barrier is higher: nine principles are longer
* Bad, because every new principle adds DoD items and friction to the pipeline

### Option C — 2-tier: core principles + operational norms (separate files)

* Good, because norms are updated without changing the contract
* Bad, because the two files diverge in terminology, which violates P4
* Bad, because it does not solve the softness of P1–P4: they stay in the core without hardening
* Bad, because it creates an additional surface for desynchronization, which violates P8 (overengineering)

## Confirmation

Once a month: check that every open ADR refers to at least one principle. Once a quarter: read `docs/principles.md` and `docs/anti-patterns.md` together. If anti-patterns has a pattern not covered by any principle, that is a signal for revision. Revision threshold: three violations of the same principle within four weeks without an ADR amendment mean that the principle is aspirational, not operational.

## Re-visit Trigger

When a second operator joins the project OR when one of P7–P9 is violated three times in a row without being recorded in an ADR. This is a signal that the principle is too expensive or unclear and needs rewording or splitting.

## Links

* Closes #117
* Referenced synthesis: `docs/synthesis/2026-04-29-pipeline-restructuring.md`
* Scratch materials: `.claude/scratch/handoff-2026-04-29/`
* Related ADRs: ADR-0025 (mutation testing), ADR-0026 (third voice fallback), ADR-0027 (domain inversion), ADR-0028 (MCP transport security)
* Operational sections extracted to runbooks (#158): `docs/runbooks/dod-checklist.md`, `docs/runbooks/adr-trigger.md`, `docs/runbooks/advisor-policy.md`
