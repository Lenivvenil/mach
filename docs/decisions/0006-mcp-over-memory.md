# 0006. Prefer MCP-retrieved context over Claude memory summaries

* Status: accepted
* Date: 2026-04-21
* Deciders: venil
* Tags: architecture, context, mcp

## Context and Problem Statement

Claude has a memory system with cross-session summaries. There are also MCP servers that read current artifacts (GitHub Issues, repo files via Serena). Two sources of context compete — how do we know which one is the source of truth.

## Decision Drivers

* Memory can lag (periodic generation), MCP is always live.
* Memory compresses; the compression is lossy.
* Fourth directive: "knowledge in tools, not in memory".
* A new session (especially another operator's) has no memory — only tools.

## Considered Options

* **Option A: Memory as primary, MCP as fallback.** Fast session start, but stale risk.
* **Option B: MCP as primary, memory as a cache of "what the user says about themselves".**
* **Option C: Disable memory for this project.** Purity of the invariant.

## Decision Outcome

Chosen option: **Option B**. Memory stays enabled — it is useful for remembering the operator's preferences (non-repo facts: their name, where they work, how they like things formatted). Memory is not used as a source of truth about the project: ADRs, issues and plans are always read through tools. Option C (disable memory) gives up useful cross-project information.

In concrete terms: the project's `CLAUDE.md` starts with the phrase "This file is a map, not the territory. Reread it at session start; do not cache it in memory." This instructs Claude not to turn a reading of CLAUDE.md into a summary in memory — it is reread every time.

### Positive Consequences

* A new session (fresh context) gets the current picture from MCP.
* Another operator opens the repo without a disadvantage (the memory is Venil's, not theirs).
* Stale risk is minimised.

### Negative Consequences

* Overhead: every session spends its first tool calls on reading state (issues, ADRs, plans).
* Memory can still lead Claude into stereotypes ("you usually do X") — explicit suppression in CLAUDE.md is required.

## Confirmation

Test: a new operator (or you yourself over HTTPs on someone else's machine) opens the repo and within an hour, without chat, reconstructs "what is done, what is in progress, which decisions are accepted". If they had to ask Venil, the invariant is broken and memory dependence has leaked in.

## Re-visit Trigger

* Claude Code gets project-scoped memory that lives in the repo as an artifact (not in the Anthropic cloud).
* It turns out that MCP latency makes session start unacceptably slow.

## Links

* `../architecture/overview.md` — where MCP stands in the architecture
* `CLAUDE.md#source-of-truth`
