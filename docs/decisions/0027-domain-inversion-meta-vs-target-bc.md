# 0027. Domain Inversion: Meta vs Target Bounded Contexts

* Status: accepted (2026-06-10)
* Superseded-by: ~
* Date: 2026-05-05
* Deciders: Lenivvenil (operator decides; draft by solutions-architect)
* Tags: domain, bounded-context, ddd, context-map, acl, meta-pipeline
* Related issue: #130

## Context and Problem Statement

The current `docs/domain/` describes the pipeline as one flat bounded context
named `claude-mini-pipeline`. This is a domain inversion: the pipeline is a
reusable process tool, not a domain. The real domains live inside the pet
projects (`archi2likec4`, `digest`, etc.), and each of them has its own
aggregate, its own invariants and its own ubiquitous language. Verraes (2025)
states the separation directly: domains and BCs do not map 1 to 1, and mixing
a technical process with a subject domain is a typical anti-pattern when
attempting strategic DDD "top-down".

The decision is architecturally significant per
`docs/principles.md#what-architecturally-significant-means-the-adr-trigger`: three triggers fire at
once. (1) A bounded context boundary changes (`claude-mini-pipeline` →
`meta-pipeline` plus separate target BCs outside this repository). (2) A new
cross-context contract appears (ACL over Conformist). (3) A constraint is
fixed that will be hard to lift in 6 months: once the artifact schema has
been distributed to target repos via `--target`, any edit to the meta-schema
becomes a migration event for all consumers.

## Decision Drivers

* **Domains ≠ BCs (Verraes 2025).** The current model confuses "what we do"
  (the pet project's domain) with "how we do it" (the pipeline). Neither
  rewording nor adding a section removes this confusion. Only a boundary
  change does.
* **Independence of pet projects.** Each pet project lives in its own repo and
  is not obliged to know that the others exist. claude-mini has no right to
  grow into a God repository that describes all pet domains centrally.
* **Principle 4 — knowledge in tools.** The goal of modeling is to name the
  entities of the ubiquitous language. If the `meta-pipeline BC` and the target
  BC really are different things, they must be different named BCs, not one.
* **Principle 8 — 2-3× margin, not 1000×.** A full DDD strategic design of all
  pet projects inside claude-mini is overengineering: it moves work from a
  specific project to the meta-repo for the sake of a structure that nobody
  will use.
* **Principle 1 — no vagueness.** A double vocabulary (top-level + meta/)
  with a single BC is guaranteed drift. Either there is one BC and one
  vocabulary, or there are two BCs and two vocabularies, one for each.
* **Compatibility with already accepted ADRs.** ADR-0020 fixes three aggregates
  and the cross-aggregate-query DoD; ADR-0024 fixes Session Continuity as
  a separate BC. Any boundary change must preserve these decisions,
  otherwise it supersedes them, and that is not the goal.

## Considered Options

* **Option A — Move-and-merge.** Move the existing
  `docs/domain/vocabulary.md` and `docs/domain/overview.md` into
  `docs/domain/meta/`; introduce `docs/runbooks/setup-target-domain.md` as
  the onboarding instruction for target projects; document the
  existing fragmented ACL implementation; move the full DDD description of
  target projects out into their own repos.
* **Option B — Keep flat BC, supplement with `meta/` overlay.** Leave
  `vocabulary.md` and `overview.md` at the top level (marked as
  deprecated) and add new terms only to `meta/`. Migrate
  gradually.
* **Option C — Full DDD strategic design of all pet projects inside
  claude-mini.** Create `docs/domain/archi2likec4/`,
  `docs/domain/digest/`, etc. in this repo; meta-pipeline is one of the
  subdomains on a par with the rest.

## Decision Outcome

Chosen option: **Option A — Move-and-merge into the `meta-pipeline` BC with an
ACL over Conformist towards the target BC.**

The boundary is drawn where lifecycle and data ownership are in fact
independent. `meta-pipeline` owns the process (FeatureRun, GovernanceRun,
TwoVoiceReview, RunbookExecution), and its vocabulary describes pipeline
steps and governance rules. A target BC owns the subject model of a
specific pet project (for example, `C4-Diagram`, `ContainerLayer` for
`archi2likec4`), and its vocabulary describes the terms of that subject
area. These two domains do not overlap: meta never reads
target domain data directly, and target never invokes meta commands.
The contact surface is the artifacts that target produces for meta
(plan.md, qa-report, commit-message) and that meta validates against
its schema.

This choice activates Principle 4 (knowledge in repo): two different
concepts get two different names and two different sets of documentation,
rather than being glued into one because they share the same infrastructure.
Principle 8 supports rejecting Option C: claude-mini should not take on
DDD modeling work for pet projects that nobody will ask for.
That is a 1000× margin over the real need. Principle 1 supports rejecting
Option B: a deprecated overlay creates two sources of truth
in parallel, which inevitably leads to divergence.

### Relationship type between the BCs: AACL (Anti-Corruption Layer over Conformist)

Target BC **conforms** to meta's artifact schema: the pipeline stages,
the governance rules, the commit-message format, the structure of plan.md and
qa-report are all dictated by meta, and target has no say in their
definition. In the opposite direction meta protects itself with an **ACL**:
before accepting an artifact from target, meta validates it against
its own schema; an invalid artifact is rejected, and the target domain does
not leak into meta.

Alternatives for the relationship type, considered and rejected:

* **Customer/Supplier** — rejected. The meta-schema does not accept requests
  from individual target projects; target cannot demand that meta
  change the artifact format. The relationship is asymmetric, but not in the
  spirit of Customer/Supplier (where the Supplier takes the Customer's needs
  into account).
* **Partnership** — rejected. There is no synchronous co-evolution: meta
  changes for its own reasons (internal ADRs), target for its own
  (product needs). Nobody waits for anybody.
* **Shared Kernel** — rejected. There is no shared code or vocabulary
  that belongs to both sides. Meta has its own vocabulary
  (`FeatureRun`, `GovernanceRun`), target has its own (`C4-Diagram`,
  `ContainerLayer`). There is no overlap.
* **Open Host Service** — rejected. The direction is reversed: target
  consumes meta's language (artifact formats), rather than meta publishing
  a standardised API for arbitrary consumers. OHS
  assumes that the upstream formalises a language for the downstream; here
  the downstream (target) submits to the language of the upstream (meta)
  without negotiation, and that is exactly Conformist.

### Key sub-decisions, recorded explicitly

For traceability, `adr-reviewer` must be able to find each item:

1. **AC#2 reinterpretation — `docs/domain/<project>/` lives in the
   pet project's repo, not in claude-mini.** The original wording of AC #2
   ("Establish `docs/domain/<project>/` for each pet-project") was
   written as if these directories were to live inside
   claude-mini. The operator clarified: each project lives independently;
   projects do not know about each other. The correct interpretation:
   `docs/domain/<project>/` is a path **inside the pet project's own
   repo**. claude-mini supplies only
   `docs/runbooks/setup-target-domain.md` as an
   onboarding template/instruction. This pull directly rejects
   Option C.

2. **AC#4 reinterpretation — the existing fragmented ACL
   implementation is the ACL.** The original wording of AC #4
   ("Implement ACL as a Python module") was a vague
   aspirational statement. The correct interpretation: the ACL is already
   implemented in three fragments:
   * `bootstrap/scripts/plan-lint.sh` — validation of `plan.md` for
     ADR discipline;
   * `bootstrap/hooks/pre-commit-governance.sh` (and
     `commit-msg-governance.sh`) — validation of Conventional Commits +
     issue-ref + ADR-ref in the commit message;
   * `@agent-domain-reviewer` — semantic check of vocabulary and
     invariant drift in `docs/domain/`.
   Each fragment covers its own class of artifacts. Consolidation into
   a single Python module is a separate follow-up issue, **not part of this
   PR**. Documenting the existing fragments as the ACL is a mandatory
   part of `/implement` for this ADR.

3. **Compatibility with ADR-0020 is preserved.** Domain Inversion changes
   the name and scope of the BC (`claude-mini-pipeline` → `meta-pipeline`), but
   does NOT change:
   * the cross-aggregate query for DoD: `FeatureRun.dod_state → done`
     requires `GovernanceRun.state = approved` AND
     `TwoVoiceReview.state ∈ {agreed, reconciled, deferred}`;
   * the four invariants of `FeatureRun` (see ADR-0020 §"Cross-aggregate
     communication" and §"Scope of extraction");
   * `SecurityReview` / `ReliabilityReview` stay in `FeatureRun` and
     do not migrate to `TwoVoiceReview`;
   * `advisor_critique` stays in `FeatureRun` and does not migrate to
     `TwoVoiceReview`.
   ADR-0020 is NOT superseded: all of its sub-decisions are, for the most
   part, structurally preserved. References to `claude-mini-pipeline` in
   ADR-0020 become technically outdated by name but remain
   semantically correct (the same set of aggregates, a new BC name).

4. **Compatibility with ADR-0024 is preserved.** Session Continuity
   remains a separate sibling BC, as declared by ADR-0024. All nine
   sub-decisions of ADR-0024 (BC placement, aggregate root,
   cross-BC reference pattern, session_id format, session-log ordering,
   linter scope, log format, separation of session-log and events.jsonl,
   stale detection) are preserved. The exact relationship between
   the `meta-pipeline` BC and the `Session Continuity` BC (sibling? nested
   inside meta?) is **TBD in a follow-up issue**, and this ADR does NOT
   decide it. ADR-0024 is NOT superseded. The current ADR-0024 wording
   "Session Continuity is a bounded context peer to
   `claude-mini-pipeline`" reads as peer to the new
   `meta-pipeline` in the same way.

5. **RunbookExecution — the fourth aggregate of `meta-pipeline`, status
   draft.** RunbookExecution is declared as the fourth aggregate root in
   the `meta-pipeline` BC on a par with FeatureRun, GovernanceRun and
   TwoVoiceReview. However, its state machine, invariants and command/event
   set are **provisional**. Before finalisation, a mini
   Event Storming session with the operator is required. Until then the
   RunbookExecution section in `docs/domain/meta/overview.md` is marked
   `status: draft`, and `domain-reviewer` does NOT block on a violation
   of its invariants (because the invariants are not fixed yet).

### Scope of artifacts (what gets committed in `/implement`)

After this ADR is accepted and implemented:

* `docs/domain/meta/overview.md` exists and contains a description of the
  `meta-pipeline` BC: four aggregate roots (FeatureRun,
  GovernanceRun, TwoVoiceReview, RunbookExecution), commands/events,
  policies, NFR. The RunbookExecution section is marked `status: draft`.
* `docs/domain/meta/vocabulary.md` exists and contains the ubiquitous
  language of `meta-pipeline` (the current `vocabulary.md` moved over, plus
  RunbookExecution terms with draft status).
* `docs/domain/context-map.md` exists with a Mermaid diagram
  showing: `meta-pipeline BC` ←AACL→ `target BC`,
  `meta-pipeline BC` ↔sibling↔ `Session Continuity BC` (relationship
  TBD in a follow-up).
* `docs/runbooks/setup-target-domain.md` exists as the onboarding
  instruction for a pet project: how to create `docs/domain/` in its own
  repo, how to register the target schema, which artifacts meta
  expects.
* The existing top-level `docs/domain/vocabulary.md` and
  `docs/domain/overview.md` are either deleted or turned into
  redirects to `docs/domain/meta/*.md` (the choice is left to `/implement`).
* `bootstrap/agents/domain-reviewer.md` is updated: it knows about the
  `meta-pipeline` BC, the four aggregates (RunbookExecution in
  draft mode), and the existence of the target BC beyond the repo boundary
  (but does not validate the target domain).
* The `docs/architecture/` document (if affected) is updated:
  every mention of the `claude-mini-pipeline` BC is replaced with the
  `meta-pipeline` BC.

### Positive Consequences

* `meta-pipeline` and the target BC get first-class identity in the
  ubiquitous language: each is a referenceable noun. Future ADRs,
  runbooks and PR descriptions refer to them unambiguously.
* Pet projects stay independent. claude-mini does not turn into a
  God repo that describes all domains. Installing claude-mini into a new
  pet project does not require it to share its domain.
* The boundary between "process" and "domain" becomes explicit. The inversion
  is removed: the pipeline is not a domain, it is a process over a domain.
* The AACL over Conformist relationship type gives a direct model for future
  target projects: "you conform to our artifact schema; we
  validate what comes in". No negotiation, no synchronous co-evolution.
* Compatibility with ADR-0020 and ADR-0024 is preserved: nothing is
  superseded, nothing is structurally rolled back.

### Negative Consequences

* **Latent enforcement.** The ADR fixes the boundary and the relationship
  types; all of the protection materialises only after `/implement` (file
  migration, `domain-reviewer` update, runbook). Between the merge of this
  ADR and the merge of the `/implement` PR the BC is renamed but not
  materialised.
* **The ACL stays fragmented.** AC#4 is reinterpreted:
  there is no single Python module, there are three bash/markdown fragments
  (`plan-lint.sh`, `pre-commit-governance.sh`, `@agent-domain-reviewer`).
  Each covers its own class of artifacts; nothing validates all
  incoming artifacts uniformly. Consolidation is a separate
  follow-up and is not closed by this ADR.
* **RunbookExecution is provisional.** One of the four aggregates of
  `meta-pipeline` ships in draft status. `domain-reviewer` cannot
  enforce its invariants until the Event Storming session. This is a
  documented seam, not a fixed problem.
* **Naming churn in existing ADRs.** ADR-0020, ADR-0024, ADR-0007 (and
  others) refer to the BC by the name `claude-mini-pipeline`. After
  Domain Inversion the BC name is `meta-pipeline`. The references stay
  technically outdated by name; the reader has to substitute
  the new name mentally. To avoid a supersede cycle, these ADRs are not
  rewritten.
* **Target repos must conform without a say.** The Conformist
  direction is asymmetric: if a target project needs a different
  plan.md format or a different governance flow, it has no canonical channel
  for demanding a change. A request to change the meta-schema becomes
  an issue on claude-mini, which merges by its own rules.
* **Schema-migration cost scales with the number of target repos.**
  Any breaking change to the meta-schema (plan.md format, the
  pre-commit-governance rules, the domain-reviewer invariants) is a migration
  event that has to be rolled out to all installed target
  repos via `--target`. The cost is proportional to the number of target
  projects.
* **Higher cognitive entry cost for a newcomer.** Before: one BC, one
  vocabulary, one overview. After: two BCs (`meta-pipeline` and
  `Session Continuity`) with a reference to a third beyond the repo boundary
  (target), a context map, an AACL relationship type. The onboarding curve
  gets steeper.
* **The `meta-pipeline ↔ Session Continuity` relationship stays TBD.**
  ADR-0024 declared Session Continuity as peer to
  `claude-mini-pipeline`. This ADR renamed the former
  `claude-mini-pipeline` and redrew its boundary, but did not describe what
  exactly the peer relationship to Session Continuity now looks like (a
  sibling under one meta umbrella? nested inside meta? a fully independent
  peer?). That decision is a separate follow-up issue.

## Pros and Cons of the Options

### Option A — Move-and-merge

* Good, because the boundary is drawn where lifecycles are in fact
  independent: process vs domain really are different things.
* Good, because pet projects stay independent; claude-mini does not
  take on the work of their DDD modeling.
* Good, because AACL over Conformist is a realistic model of the
  relationship: meta dictates the format, target submits, meta validates.
* Good, because ADR-0020 and ADR-0024 are preserved without being superseded.
  It is only a BC rename, not a structural rollback.
* Good, because the migration is mechanical: move two files into
  `meta/`, write a context map, write an onboarding runbook.
* Bad, because enforcement stays latent until `/implement` is merged.
* Bad, because AC#4 is reinterpreted as "ACL = the three
  existing fragments"; the single Python module remains a
  follow-up, and a naive reader expects more.
* Bad, because RunbookExecution ships in draft mode, so
  `domain-reviewer` consistency weakens on one of the four
  aggregates.
* Bad, because the relationship to the `Session Continuity` BC is reopened:
  ADR-0024 described a peer to `claude-mini-pipeline`, and now it is a peer to
  what exactly? This is TBD.

### Option B — Keep flat BC, supplement with `meta/` overlay

* Good, because it does not require an immediate move; the migration is
  gradual and the risk of error is lower.
* Good, because existing references to `vocabulary.md` and
  `overview.md` stay valid for a short time.
* Bad, because two vocabularies appear under one BC, which is guaranteed
  drift between the deprecated top level and the new `meta/`. This violates
  Principle 1 (no vagueness).
* Bad, because the actual BC boundary does not change. It is a
  cosmetic edit of the file layout disguised as an architectural
  decision. The domain inversion is NOT removed.
* Bad, because new terms will have to be placed "either there or
  here", with the choice justified every time, because the boundary is not
  clean.
* Bad, because a migration "later" never finishes in practice:
  deprecated files live forever and the vocabulary drifts.

### Option C — Full DDD strategic design of all pet projects inside claude-mini

* Good, because there is one central overview of all domains; easy to see for
  one operator with one brain.
* Bad, because pet projects lose their independence: to change
  its own domain model, a target must open a PR to claude-mini.
  This violates the basic decision "projects do not know about each other".
* Bad, because claude-mini becomes a God repo responsible for
  all of the operator's domains. Its volume grows in proportion to the number
  of pet projects; none of them will get enough depth.
* Bad, because by Principle 8 this is a 1000× margin: who will
  keep the DDD model of `digest` or `archi2likec4` in sync with the
  code of those projects? Nobody. The model is outdated the moment it is
  created.
* Bad, because it was explicitly rejected by the operator; the AC says
  "**Non-Goals:** Full DDD strategic design for every pet-project".

## Confirmation

After this ADR is accepted and implemented in `/implement`:

1. **`docs/domain/meta/overview.md` exists** and describes the
   `meta-pipeline` BC: four aggregate roots, commands/events,
   policies. The RunbookExecution section is marked `status: draft` and
   has no invariants.
2. **`docs/domain/meta/vocabulary.md` exists** and contains the
   ubiquitous language of `meta-pipeline` (including the current terms
   `FeatureRun`, `GovernanceRun`, `TwoVoiceReview`, `dod_state`,
   `Advisor`, etc. + new draft terms for RunbookExecution).
3. **`docs/domain/context-map.md` exists** with a Mermaid diagram
   showing the AACL relationship `meta-pipeline BC ←AACL→ target BC`
   and the (TBD) relationship to `Session Continuity BC`.
4. **`docs/runbooks/setup-target-domain.md` exists** and describes
   how a pet project sets up its `docs/domain/` (inside
   its own repo), how it registers the target schema, and which
   artifacts meta expects.
5. **`bootstrap/agents/domain-reviewer.md` is updated** and knows about
   `meta-pipeline` (4 aggregates, RunbookExecution draft) and about
   the existence of the target BC beyond the repo boundary. It does not
   validate the target domain.
6. **The existing top-level `docs/domain/vocabulary.md` and
   `docs/domain/overview.md` are migrated** (either deleted, or
   redirect stubs to `meta/`). Exception: `docs/domain/session-
   continuity/` (a separate BC per ADR-0024) stays where it is.
7. **Documentation of the existing ACL.** `docs/domain/meta/overview.md`
   §"ACL" lists the three fragments: `bootstrap/scripts/plan-lint.sh`
   (plan ADR discipline), `bootstrap/hooks/pre-commit-governance.sh` +
   `commit-msg-governance.sh` (commit message + issue/ADR refs),
   `bootstrap/agents/domain-reviewer.md` (vocabulary/invariant drift).
   The scope of each is stated, and it says explicitly that consolidation is
   a follow-up.
8. **Follow-up issues are created:**
   * Event Storming for RunbookExecution — finalisation of the state machine
     and invariants.
   * Clarification of the `meta-pipeline ↔ Session Continuity` relationship
     (sibling/nested) — a future ADR.
   * Consolidation of the ACL into a single Python module (or a decision to
     keep the fragmented form) — a future ADR.
9. **None of the four FeatureRun invariants (ADR-0020) is
   violated.** The cross-aggregate DoD query reads unchanged.
   `SecurityReview`, `ReliabilityReview`, `advisor_critique`
   stay in FeatureRun.

## Re-visit Trigger

Re-open this decision when **any one** is true:

* **Event Storming for RunbookExecution showed that it is not one
  aggregate.** If ES reveals that RunbookExecution is better split
  into two or merged with another existing aggregate, the next
  ADR revises the aggregate set of `meta-pipeline`.
* **The `meta-pipeline ↔ Session Continuity BC` relationship is described
  as nested, not sibling.** If the follow-up decides that
  Session Continuity sits "inside" meta (for example, Continuity
  becomes part of RunbookExecution), that ADR revises the
  context map.
* **A target pet project requires meta to read its domain data
  directly.** If a real use case arises where meta has to
  look into the target domain (for example, for specialised
  validation or metric aggregation), the AACL Conformist direction
  breaks. The next ADR remodels the relationship type.
* **ACL fragmentation becomes a maintenance liability.** If
  drift between `plan-lint.sh`, `pre-commit-governance.sh` and
  `domain-reviewer` accumulates to the level where invariants
  overlap with conflicts or are duplicated, it is time
  for the next ADR, on consolidation.
* **A meta schema migration breaks downstream targets at scale.** If
  a change to the meta-schema (plan.md format, governance rules)
  requires manual migration in more than two target repos at the same time,
  the next ADR must describe a migration protocol (versioning,
  compatibility window, deprecation policy).
* **A second pet project appears that repeats the target structure.**
  Once there is a second real target (besides `archi2likec4`),
  re-check that the Conformist direction really works
  both ways and that targets do not try to negotiate through meta
  as if through Customer/Supplier.

## Links

* GitHub issue #130 — Domain Layer Refactoring problem statement and
  acceptance criteria.
* `docs/decisions/0020-god-aggregate-sub-aggregate-extraction.md` —
  the previous record of the three aggregate roots inside
  `claude-mini-pipeline`. This ADR changes the BC name to
  `meta-pipeline`; the structural set of aggregates and the invariants
  are preserved (see §"Compatibility with ADR-0020").
* `docs/decisions/0024-session-continuity-bc-and-state-schema.md` —
  Session Continuity BC. Preserved as a separate BC; the exact
  relationship to the `meta-pipeline` BC is TBD in a follow-up.
* `docs/decisions/0007-read-only-critic-agents.md` — definition of the
  read-only critics; `domain-reviewer` is updated as a consequence of
  this ADR.
* `docs/principles.md#4-knowledge-lives-in-the-repo-in-the-repo-or-nowhere` —
  Principle 4: different things get different names in the ubiquitous
  language.
* `docs/principles.md#8-antifragility-by-domain-a-2-3x-margin-not-1000x` —
  Principle 8: the basis for rejecting Option C.
* `docs/principles.md#1-vagueness-is-a-violation` — Principle 1:
  the basis for rejecting Option B (double vocabulary with one BC).
* `docs/principles.md#what-architecturally-significant-means-the-adr-trigger` — the three
  architectural-significance triggers that fire here.
* `docs/domain/overview.md` — current `claude-mini-pipeline` BC
  overview; will be moved to `docs/domain/meta/overview.md` during
  `/implement`.
* `docs/domain/vocabulary.md` — current ubiquitous language; will be
  moved to `docs/domain/meta/vocabulary.md` during `/implement`.
* Verraes M. (2025) — the statement "domains and BCs don't map 1
  to 1"; the source of the problem statement.
* DDD Europe 2025 / Synpulse8 AACL pattern — external reference for
  AACL (Anti-Corruption Layer over Conformist) as a relationship type
  between BCs.
* `bootstrap/scripts/plan-lint.sh`, `bootstrap/hooks/pre-commit-
  governance.sh`, `bootstrap/hooks/commit-msg-governance.sh`,
  `bootstrap/agents/domain-reviewer.md` — the three fragments of the
  existing ACL (see AC#4 reinterpretation).
