# 0007. All specialist agents are read-only critics, never authors

* Status: accepted
* Date: 2026-04-21
* Deciders: venil
* Tags: agents, orchestration, responsibility

## Context and Problem Statement

Subagents in Claude Code can have full `tools: "*"` access and write to the repo. That is tempting: "let `adr-author` write the whole ADR itself". But the combination of autoMode + powerful subagents creates a situation where responsibility is blurred: who is the author of the ADR — the human who called the subagent, or the subagent that wrote the file?

## Decision Drivers

* Second directive: "Claude is a pedantic partner, not an expert. The only author is the human."
* Lossy brief on Task-tool subagent invocation — a read-only critic does not suffer from this, an author subagent does.
* Retrospective audit: if a subagent wrote something bad, it is unclear who found it and when.
* PR review process: the human expects to see their own diff, not a third party's.

## Considered Options

* **Option A: All agents are read-only — they read, critique and return a textual assessment.** The human takes the actions through `gh` / `edit`.
* **Option B: Some agents are authors, some are critics.** `adr-author` writes on its own, `adr-reviewer` critiques.
* **Option C: All agents can write, but only to draft branches, and merge is always done by a human.** Safety net through branches.

## Decision Outcome

Chosen option: **Option A for agents, but skills are authors**. This distinction is critical: **agents are subagents in the Claude Code sense** (invoked via `Task` or `@agent-name`); **skills are structured prompts/tools that the main loop uses**. The `adr-author` skill writes an ADR, but under main-loop authority; it is not a separate subagent with its own context. The `adr-reviewer` agent is a separate read-only subagent that looks through the diff.

Option B has a confusion: an "author" as an agent does the work that Venil should do personally. Option C adds draft branches, which create review overhead without solving the problem (who is the author? still the subagent).

### Positive Consequences

* Responsibility for every file in the repo lies with the human or with the main loop (which is under the human's control).
* Agents as mental load balancers: they take on the completeness check without distracting the main loop.
* Easy to audit: PR git blame shows your authorship line, not a subagent's.
* A soft push towards engagement: you have to read the findings and apply them, not accept "done".

### Negative Consequences

* A possible speedup from parallel authoring subagents is lost.
* Critics' findings may be ignored in a hurry — human discipline.
* The skill vs agent distinction is not obvious to a newcomer — documentation is required.

## Clarification: two subcategories of agents

After implementation it became clear that agents fall into two classes:

**Pure critics** (read only, return a markdown report):
- `adr-reviewer`
- `domain-reviewer`
- `backlog-groomer`
- `security-reviewer`
- `docs-reviewer`

These have tools only from the read-only set (Read, Glob, Grep, read-only MCP calls, `git diff`-like Bash). They never write to the file system and do not mutate GitHub.

**Author-gateways** (have limited Write for invoking skills):
- `domain-researcher` — invokes the `domain-discovery` skill, which writes to `docs/domain/<bc>/overview.md`
- `solutions-architect` — invokes the `adr-author` skill, which writes to `docs/decisions/NNNN-*.md`

These agents do not "write code" in the implementation sense — they are hubs for structured author skills whose product is docs artifacts (not source code). The skill itself controls what exactly gets written, through a rigid-interview protocol (≥3 options, Bad≥Good, etc.). The agent is just a context wrapper.

What this is NOT:
- Not authors of production code — no agent can edit `.py`, `.go`, `.ts`, `.js`, etc.
- Not GitHub mutators — none has `mcp__github__create_*`, `mcp__github__update_*`, `mcp__github__close_*`.

## Confirmation

Automated check in CI:

- Pure critics (5 files) — do not have `Edit`, `Write`, `mcp__github__create*`, `mcp__github__update*` in frontmatter.
- Author-gateways (2 files) — have `Write`, but do not have `Edit` or mutating MCP tools (they write new files through skills, they do not edit existing ones).
- No agent has `Bash` without a whitelist pattern.

## Re-visit Trigger

* Claude Code gets native support for "assistant contributor" roles (a subagent writes, but marks the file with special author metadata).
* The number of subagent invocations per day is > 20 — then manual integration of findings becomes a bottleneck and partial automation is needed.

## Links

* `bootstrap/agents/` — all seven agents with tool-constrained frontmatter (pure critics — read-only tools; author-gateways — Write for docs skills only)
* `../principles.md#2`
