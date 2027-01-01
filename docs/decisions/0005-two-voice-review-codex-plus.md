# 0005. Two-voice code review with Codex on ChatGPT Plus

* Status: accepted
* Date: 2026-04-21
* Amended: 2026-06-10 — model pin `gpt-5.2` → `gpt-5.5`: `gpt-5.2` retired for ChatGPT accounts (400 invalid_request_error), see #266. The decision (pin a stable Plus model, graceful degradation) does not change — only the pin value does.
* Deciders: venil
* Tags: quality, review, cost

## Context and Problem Statement

Single-model review has systematic blind spots — a class of errors that one model family recognises poorly and another catches immediately. For serious personal projects (where there is nobody to redo the work if there is a bug), a second independent opinion raises quality at zero additional cost, given an already paid ChatGPT Plus subscription with Codex CLI via sign-in-with-ChatGPT (not API billing).

## Decision Drivers

* Independent model family — GPT-5.2/5.3 and Claude Sonnet/Opus catch different classes of bugs.
* Zero marginal cost — ChatGPT Plus is already paid for on a personal account.
* Plus-OAuth is unstable for the newest Codex models (intermittent "model not supported" on gpt-5.3-codex per GitHub issues openai/codex#14181, openai/codex#14735) — graceful degradation is needed.
* ChatGPT Plus limit: 10-25 Code Reviews per week — a hard cap that can run out in an intensive week.

## Considered Options

* **Option A: Single-voice, only `/review` from Claude.** Fast, without graceful degradation issues.
* **Option B: Two-voice Claude + Codex Plus with a hard dependency.** If Codex is down — merge is blocked.
* **Option C: Two-voice with graceful degradation.** Codex is down → open a `type:deferred-review` issue, merge is not blocked. Pinned model `gpt-5.2` (more stable than gpt-5.3-codex).
* **Option D: Two-voice Claude + local Qwen3-Coder.** No external dependencies, but on an Intel Mac mini it is 3-8 tokens/sec — painful.

## Decision Outcome

Chosen option: **Option C**, with Option D as a fallback after several Plus quota failures in a row. Graceful degradation is critical: without it a Codex flake blocks the whole pipeline, and that would violate the fourth directive of `docs/principles.md` ("knowledge in tools"), turning the review stage into a source of deception instead of a quality gate.

Pinned `gpt-5.2` is more stable than `gpt-5.3-codex` — we accept slightly lower quality for the sake of predictability. The model pin is in `~/.codex/config.toml`, not hard-coded in scripts.

### Positive Consequences

* The pattern is already confirmed by the smoke test: Codex found a real miss (`pytest` in `pyproject.toml`) that `/review` had let through.
* Zero additional cost (Plus is already paid for).
* Graceful degradation: a Codex flake = a `type:deferred-review` issue, does not block work.
* `/review` + `/codex-review` are aggregated — Claude sees the Codex findings and can respond to disagreements, which increases the engagement of both reviewers.

### Negative Consequences

* Plus limits (10-25 reviews/week) set an upper bound — under intensive work the quota may close out the week, and several PRs will go without two-voice.
* Pinning to `gpt-5.2` sacrifices the quality of the newest Codex; a regression will not be found until the model comes back.
* Possible overload of findings from two reviewers — when they disagree on minor points, the human loses time resolving it.
* An additional external service in the critical path — Plus downtime effectively makes some PRs "under-reviewed".

## Confirmation

Effectiveness criterion: over 30 days of work Codex found ≥ 1 non-false-positive in a PR that `/review` had let through. If not — two-voice does not justify itself, return to Option A. If yes — continue.

Operational criterion: the number of `type:deferred-review` issues is < 20% of all PRs — otherwise the Plus flake is too frequent and we are effectively working without a second review. If exceeded — start trialling Option D (local Qwen3-Coder) as a replacement.

## Re-visit Trigger

* Anthropic releases a primitive for multi-provider review (for example, Claude Code can natively call OpenAI).
* Reliable benchmarks are published showing that Plus-stable Codex `gpt-5.2` is significantly worse than the new one (then change the pin).
* A local Qwen3-Coder (or an equivalent) becomes performant on available hardware (for example, an upgrade to a Mac mini M5 with an NPU).
* `type:deferred-review` issues exceed 20% — the Plus-OAuth flake is no longer rare.

## Links

* `graceful-degradation` implementation: `bootstrap/scripts/review-codex.sh`
* Plus model pin: `bootstrap/templates/codex-config.toml`
* GitHub issues on the Plus-OAuth flake: openai/codex#14181, openai/codex#14735
