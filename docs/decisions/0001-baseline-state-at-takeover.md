# 0001. Baseline state at takeover

* Status: accepted
* Date: 2026-04-21
* Deciders: venil
* Tags: architecture, bootstrap, baseline

## Context and Problem Statement

The `claude-mini` project does not start from scratch. It was preceded by a series of sessions that set up a Mac mini 2018 for Claude Code, a migration to an enterprise workflow (14-day path), and an end-to-end smoke test on `Lenivvenil/venil-smoketest-20260420`. All of these decisions were made implicitly or are scattered across documents outside this repo (`mac-mini-claude-code-setup.md`, `mini-enterprise-workflow-state.md`, `Claude_Code_Enterprise_Workflow.md`). Without a baseline ADR they do not exist as decisions in the formal sense: 6 months from now someone (including us) will reopen the debate from zero.

This ADR records the context as it is at the moment the repo is born, to serve as an anchor for later ADRs.

## Decision Drivers

* No baseline = no way to tell "it has been like this for a long time" from "this needs rethinking".
* The source documents (in `mac-mini-claude-code-setup-final.md` and `mini-enterprise-workflow-state.md`) mix hardware, universal and decisions — they cannot be imported directly as ADRs.
* When migrating to Linux or bringing in a second operator, a baseline ADR is the only way to quickly understand what is settled and what is open.

## Considered Options

* **Option A: Import the existing documents as is into `docs/decisions/`, splitting them into ADRs by hand.** Every technical choice → a separate ADR.
* **Option B: One baseline ADR that lists what is accepted as is, without a detailed defence of each item; detailed ADRs are written only for decisions that are expected to be revisited.**
* **Option C: Do not write a baseline ADR; start writing ADRs only for new decisions made in this repo.**

## Decision Outcome

Chosen option: **Option B**, because (1) a full import (A) takes weeks and recreates the rationale after the fact, which violates the principle "an ADR is written before the decision, not after" from `docs/principles.md`; (2) the absence of a baseline (C) creates a vacuum in which future decisions will endlessly ask "why is the base architecture like this". Option B is a compromise: the baseline documents what exists without back-rationalization, and key decisions get their own ADRs.

### Positive Consequences

* Future ADRs have a reference point.
* A newcomer to the project sees the boundary between "given" and "open".
* Does not require days of rewriting rationale.

### Negative Consequences

* This ADR is not MADR 4.0 in the strict sense: for most items there were no "Considered Options" in a formal process; they accumulated organically.
* The decomposition work is deferred: some future ADRs will treat items from this list as "given", which may hide weaknesses of an early choice.
* On migration (for example, to Linux) the baseline will have to be reassessed — what is now taken as given.

## Baseline inventory (as of 21 April 2026)

The following choices are taken as given. Each can be opened for review through a separate ADR.

**Hardware / OS:**

* Mac mini 2018 Intel i7 32 GB RAM (for details see `bootstrap/hardware/mac-mini-2018.md`)
* macOS Sequoia 15.7.5
* Headless mode over Tailscale SSH

**AI stack:**

* Claude Code native binary (`~/.local/bin/claude`) v2.1.114+
* Claude Max subscription, Opus 4.7 (1M context) as advisor, Sonnet 4.6 as main loop
* Codex CLI via ChatGPT Plus for two-voice review (pinned model `gpt-5.2`)

**Tooling:**

* Homebrew `/usr/local` (Intel path)
* mise for runtime management (Python 3.13, Go 1.24, Node 22)
* uv 0.11.7 for Python projects
* ripgrep, jq, starship, Ghostty

**Secrets:**

* macOS Keychain + age 1.3.1 / sops 3.12.2
* `SOPS_AGE_KEY_FILE` exported in `~/.zshrc`

**MCP servers (user-scope):**

* Serena (uvx) — semantic navigation
* GitHub (HTTP, PAT from Keychain)
* Context7 (HTTP, no auth)

**Claude Code config:**

* RTK 0.37.1 as a PreToolUse hook on Bash
* deny-rules: `.env*`, `secrets/**`, `~/.ssh/**`, age-key paths
* auto-mode + `disableBypassPermissionsMode=true`

## Confirmation

The baseline is confirmed when `./bootstrap/universal-setup.sh --check` on a clean machine (after the hardware runbook) returns exit 0 and reports "no drift from baseline". An automated test is added to CI as the `baseline-verification` job.

## Re-visit Trigger

This ADR is revised or extended on:

* Migration to a new hardware platform (for example, Linux after 2027)
* A major Claude Code update that changes the configuration location
* The appearance of official Anthropic tooling that displaces part of this baseline (for example, native governance)
* A change of subscription model (Plus → Business, or Claude Max → Enterprise)

## Links

* Architecture overview: `../architecture/overview.md`
* Layers: `../architecture/layers.md`
* Sources: external documents `mac-mini-claude-code-setup-final.md`, `mini-enterprise-workflow-state.md`, `Claude_Code_Enterprise_Workflow.md` (from project knowledge)
