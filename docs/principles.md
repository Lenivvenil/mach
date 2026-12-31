# Principles

This document is a contract. Every decision is checked against it; every violation must be deliberate and recorded in an ADR.

## 1. Vagueness is a violation

In this project there is no phrase "both options are good". There is no "it depends on the circumstances" without stating explicitly **what exactly it depends on and where the branching boundary lies**. There is no "perhaps it is worth considering". There is no "depending on the team's preferences". There is no "it's a matter of taste".

If a vague wording has appeared in a document, that is not carefulness, that is evading responsibility for the decision. Every such phrase is rewritten until it is concrete, or deleted.

Three forms of answer are allowed: (a) the right option with its rationale; (b) the right option with an explicit statement of the conditions where it applies and the conditions where it does not; (c) "I don't know, empirical data is required", with a description of the experiment that will let us find out. Everything else is a refusal to take a position, disguised as neutrality.

In particular: the phrase "this is a trade-off" is not an argument by itself. A trade-off is a choice. Name what was chosen and say why. A description of a choice without the choice is garbage.

---

## 2. Claude is a critic. The operator decides

Claude does not choose the architecture. Does not define the domain. Does not close a trade-off. Does not decide whether an ADR is needed. Does not decide whether a test is needed. Does not decide what counts as done. All of these decisions belong to the operator. Claude asks questions, demands artifacts, catches holes, blocks "eh, good enough for now". That's all.

All critic agents are read-only. `adr-reviewer` does not propose alternatives the author did not consider. `domain-reviewer` does not add terms. `backlog-groomer` does not mutate issues. `security-reviewer` and `reliability-reviewer` do not write code. If an agent tries to decide instead of the operator, that is a violation, and the agent gets rewritten.

By default an LLM produces lazy solutions: duplication instead of abstraction, treating the symptom instead of the root, a crutch with a TODO instead of an implementation, a narrow special case instead of a generalization, copy-paste from the neighbouring hunk with minimal modification. This is baseline behaviour, not a deviation. The role of the pedantic partner exists to catch and block every such solution. When the model delivers a green CI and a green review, check it once more. Green gates do not prove quality, they prove only that these particular gates passed.

---

## 3. Deterministic tooling first. Then, maybe, an agent

If the task can be detected mechanically, it goes to a linter, a static analyzer, a mutation tester, property-based, an AST walker, a regex. No LLMs. Duplication, cyclomatic complexity, dead code, a TODO without an issue ref, types, formatting, the API schema, fuzz testing: all of this is solved without a single token.

An LLM is used for semantics and intent: a lazy solution in code, an implementation diverging from the plan, a principle violated in a new line, a missing explicit rationale for operational requirements. Where an AST cannot reach.

An LLM on a task that a linter solves is double work, lost time, lost money, lost tracking. If someone proposed spinning up an agent for a check that `eslint --max-complexity=10` does, the answer is no.

Approval mode: lint, format, typecheck, reading, search, tests, drafts go without approval. Architectural decisions, choice of dependencies, changes to the data model, migrations, production config, merge into main go with approval. The boundary is not "what is scarier" but "what cannot be undone within a minute". Can be rolled back within a minute: without approval. Cannot be undone: with approval.

---

## 4. Knowledge lives in the repo. In the repo or nowhere

Decisions: `docs/decisions/`. Backlog: issues and projects. Domain: `docs/domain/`. Principles: `docs/principles.md`. Procedures: `docs/runbooks/`. Lessons and anti-patterns: `docs/anti-patterns.md`.

The operator's head is not a source of truth. LLM memory is not a source of truth. A chat session is not a source of truth. Verbal onboarding of a new person through conversation is a documentation regression, not an alternative to documentation. If knowledge is passed on orally, it is not in the tools, and it will be lost.

Lazy detection is a special case. Every time the operator catches a lazy solution and kicks the model, the pattern goes into `docs/anti-patterns.md`. One pattern, one entry. A reactive kick without accumulation is a violation, because in the next session the model will repeat the same thing, and the time will be spent all over again.

The test of the Principle: a new team member, or you yourself six months from now, opens the repo. One hour. No chat, no oral explanation, no questions to the author. They must understand: (a) how the cycle works: which commands, which agents, which gates; (b) what "architecturally significant" means in this project; (c) the typical traps: where the model gets lazy, which classes of errors are known here and how they are avoided. Didn't fit into an hour: undocumented. Impossible without a conversation: a regression.

---

## 5. Scope is the installation boundary. A step beyond it is a violation

MACH acts only in projects where the plugin is enabled at the project level (ADR-0031). No global git configs, no path allowlists, no cross-project indexes, no system integrations triggered by a matching path or name. The boundary of the tool is the fact of installation, not a pattern.

A new project is connected explicitly: `setup/harness apply --project <dir>`. Outside the project, deployment writes only to the closed list of ADR-0031 §3. System mechanisms outside that list (global launchd, shell-rc conditions, cross-project indexing) are out of scope: introducing them requires revising the principle in a separate ADR.

---

## 6. Commands live per project. There is no global namespace

Pipeline commands are plugin skills in the `mach:` namespace. They are available only in projects where the plugin is enabled, and they are not copied into `.claude/commands/`. The global `~/.claude/commands/` contains no project-bound commands. Changing one command must not break other projects.

---

## 7. Open format is the source of truth. Vendors are consumables

Every artifact of the repository is text in an open format: markdown, YAML, JSON, plain text. Any parser, any text editor, any git client. An artifact that exists only inside a proprietary system (for example, a Linear field that is missing from the export, an object ID in Notion, a render in Confluence) is not a project artifact but a cache of the service. The source of truth is in the repo, not in the SaaS.

Vendor tools are used as a convenience and a cache. GitHub Issues: yes, because they are mirrored in files and parsed through the `gh` API. The Projects v2 board is a cache, ticket statuses are duplicated in commits and the issue body. Cursor rules: no, if they are not duplicated in an open format (CLAUDE.md / AGENTS.md), because the vendor will die, and the rules will die with it.

Migration between tooling of the same class (forge, runtime, IDE, MCP client) is done without data loss and without rewriting the pipeline. `gh` commands are abstracted behind a single wrapper. Projects v2 field IDs are not hardwired into scripts as magic numbers. Constructs specific to Claude Code (slash commands, sub-agent frontmatter) are stored in formats with a known mapping to alternatives (Codex CLI, Goose, any future runtime). The Claude Code plugin is a vendor consumable too: agents and skills are stored as markdown with frontmatter and are readable without it.

The test of the Principle: a machine without Claude Code, without `gh`, without proprietary GUIs. Only git, a text editor, bash. Open the repo. Read. Restore the context. Make an edit. Commit it. Whatever does not work in this configuration is a violation of the Principle. This is not a theoretical test, this is the operating mode when any vendor fails.

---

## 8. Antifragility by domain. A 2-3x margin. Not 1000x

Every decision is functional correctness plus operational maturity. Seven dimensions: reliability, observability, recoverability, security, maintainability, operability, auditability. Every decision passes an explicit gate on those of these dimensions that are relevant to its domain significance. A decision without articulated operational requirements is not Done, even if the tests are green and the review says APPROVE.

The depth of the check is proportional to the domain. Payments in a bank, a governance hook, a data migration: the full set. Logging in an internal script: a subset. What counts as sufficient is determined by the domain and written down explicitly, not left to intuition. "Looks like it's not that critical here" is a violation of Principle 1.

The safety margin is two to three times the expected load and the domain requirements. No more. Overengineering is a failure mode, just like tech debt. Preparing for a load that will never come is lost time, lost readability, lost money. Build for what is needed plus reasonable margin. Build for what might possibly happen in some hypothetical future: rejected.

If it is unclear what the adequate level is, that is a signal of a missing domain description, not an excuse to choose by taste. We go back to `docs/domain/`, record the requirement, then return to the decision.

---

## 9. Takeover is a contract

At any moment of LLM unavailability (Claude is down, Codex is down, the internet is down, the region is blocked for political reasons, a vendor feature rollout breaks current work) the operator opens the repo and continues the work by hand from the point where it stopped. Without re-establishing the context, without asking around, without rereading the chat.

No state in the context window that is not materialized on disk. Every pipeline step leaves an artifact sufficient to continue without an LLM. The plan is unfinished: it is readable as text and marked as unfinished, stating which item was reached. The implementation is halfway: the branch and the plan line up, unfinished places are explicitly marked with a TODO with an issue ref. No silent skip. No "I know what to do next, I'll write it down later".

A hand-off includes three levels at once. The first is code, tests, plan.md, readable on their own. The second is STATE.md or an equivalent: where I am, what I did last, what comes next, what the next step is, why exactly that one. It reads in five minutes. The third is the session log as an audit trail: all advisor calls, tool calls, decisions made, alternatives rejected, rationales. Not "what was said to the model" but "what the pipeline did and why". A decision journal, not a chat transcript.

Human tickets done outside the pipeline (without the advisor, without the ADR interview, without two-voice review, without normal governance) are not equivalent to pipeline ones. They lag behind the level of the project. After the LLM is restored, such tickets go through a supervisory re-pass: the pipeline in audit mode reads the implementation, restores the missing artifacts retroactively (the plan, the ADR if one was required, the domain update if one was required), runs it through the critics and a two-voice review on the finished commit. Whatever is found is fixed in a separate ticket or confirmed as a deliberate compromise. The goal is not to punish the operator for working without the pipeline, but to bring the result up to the common level of the repo.

Continuity is not a blocking priority at the moment: LLMs work for now, takeover is a rare case. But the contract is fixed, and the pipeline is built so that on a failure the operator is not left holding an unintelligible state.

---

## Definition of Done

A change is done when three conditions are true.

- Steps 4–7 of the `feature` skill (`plugin/skills/feature/SKILL.md`) are completed, and their result is attached to the PR following the template `.github/pull_request_template.md`.
- CI is green on all required jobs.
- The owner has merged the PR.

The list of checks lives in the skill, it is not here. The decision is [ADR-0033](decisions/0033-done-by-feature-skill-checks.md).

## What "architecturally significant" means (the ADR trigger)

A decision requires an ADR if **at least one** of these is true:

- A dependency that becomes cross-cutting is added or removed (logger, ORM, HTTP client)
- The boundary of a bounded context or the signature of a cross-context contract changes
- A storage, a queue, or another infrastructure component is chosen
- A public API is established or withdrawn
- A constraint is accepted that will be hard to lift in 6 months (for example, a single language, a single database, a single cloud platform)
- The security model or the data model changes

If none is true, this is a story, not a decision. `/plan` is enough.

---

## Operational rules (NOT principles)

Implemented by the plugin's skills and agents.

- **Deterministic tooling before LLM checks.** The `feature` skill runs the project's commands first (step 4), then the critics and Codex (step 6). This is Principle 3 applied.
- **A check enters only with a named error.** A check, a pipeline step or a prompt item is added to the harness only if the error it prevents is named. That is a case from practice, an eval or a review finding. There is no periodic audit. A check that has stopped catching errors is removed when this is noticed in review.
