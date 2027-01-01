# AGENTS.md — MACH

> Instructions for any agent. Claude Code reads this file by itself, a CLAUDE.md is not needed.

## Where knowledge lives

| What | Where |
|---|---|
| Tasks | GitHub Issues |
| Architecture decisions | `docs/decisions/` (MADR 4.0) |
| Principles | `docs/principles.md` |
| Typical LLM traps | `docs/anti-patterns.md` |
| Port from v1 to v2 and the file ledger | `docs/port/PLAN.md`, `tools/port-run/ledger.tsv` |
| How to deploy the harness | `DEPLOY.md` |
| Retired v1 files | `docs/history/` (copies in their original wording, listed in the ledger) |

The operator's head, the memory of an LLM and a chat history are not sources of truth. What is not written in the repository will be lost.

## Layout

```
plugin/                  — the harness: a Claude Code plugin
├── agents/              — nine roles, called when needed
├── skills/              — feature, plan, adr-author, codex-review, handoff,
│                          domain-discovery, backlog-review, project-health
├── hooks/hooks.json     — the commit format hook
├── scripts/             — the hook itself and its tests
├── bin/                 — config (validates and reads the config), jev-check
└── config/              — schema.json and defaults.json
.claude-plugin/marketplace.json — catalog for `claude plugin marketplace add`
setup/harness            — assess / apply / verify / uninstall, two layers
tests/                   — suites per part, coverage gate, end-to-end run, acceptance with live Claude
tools/port-run/          — the port ledger and its check
bootstrap/hardware/, bootstrap/scripts/mini-*  — the owner's machine, a Mac mini
```

## Language

Everything in the repository is in English. Four things stay in Russian because they work in it or are kept as they were: the `ru` labels of `setup/harness`, the trigger phrases in skills, the Russian words that `.semgrep/hedging.yml` accepts, and the archive in `docs/history/`.

## Checks

```bash
claude plugin validate plugin --strict
bash scripts/lint-prompts.sh plugin/agents/*.md plugin/skills/*/SKILL.md
bash tools/port-run/ledger-check.sh
bash tests/lint/no-hardcode.sh
bash tests/config/run.sh
bash tests/setup/run.sh
bash tests/jev/run.sh
bash tests/scripts/run.sh
bash plugin/scripts/test-commit-msg-check.sh
bash bootstrap/scripts/test-mini-preflight.sh
bash tests/coverage.sh                 # runs the six suites above, not the linters; 80% for Python and for shell
bash tests/e2e/run.sh                  # real Claude Code with a stub model, no key needed
bash tests/acceptance/deploy-bare.sh   # needs a subscription key, exits 77 without one
bash tests/plugin-scope/no-plugin-no-writes.sh   # needs a subscription key too
```

A new script that runs on a user's machine needs a suite: `tests/coverage.sh` fails when none runs it.

## How a task runs

`/mach:feature <N>` takes a task from the issue to a pull request: branch, `plan.md`, an ADR when the change is architecturally significant, implementation, the project's checks, comparison with the acceptance criteria, critics for the parts that changed, Codex, commit and pull request, hand-off. The owner merges.

## Hard rules

1. An architecturally significant decision is recorded as an ADR in a pull request of its own, before the implementation. An agreement in a chat is not a decision.
2. A pull request refers to its task: `Closes #NNN`. CI checks the body for it. If there was an ADR, add `Implements docs/decisions/NNNN-*.md`.
3. Commits and pull request titles follow Conventional Commits: `type(scope): message`. The plugin's hook checks the commit subject. With a squash merge the title becomes the subject on main.
4. An accepted ADR is not edited, except for its status. In January 2027 the ADRs were translated from Russian; no decision was changed.
5. Do not move `plugin/` or `.claude-plugin/marketplace.json`: projects enable the plugin from this tree at local scope.
6. A rule, a check or a line of a prompt enters the harness only if it names the failure it prevents (`docs/port/PLAN.md` §2).

## MCP servers

`.mcp.json` in the root connects three servers. The transport policy is in ADR-0028.

| Server | Transport | Version | Why |
|---|---|---|---|
| Serena | stdio | `v1.2.0` | Navigation by code symbols |
| Context7 | stdio | `2.2.4` | Current documentation of libraries |
| GitHub | HTTP | — | Issues, pull requests, actions |
