# 0028. Pin MCP server versions, enforce stdio-by-default, and restrict external-HTTP to an allowlist

* Status: accepted (2026-06-10)
* Superseded-by: ~
* Date: 2026-05-06
* Deciders: Lenivvenil (operator decides; draft by solutions-architect)
* Tags: security, mcp, supply-chain, tooling, transport
* Related issue: #137

## Context and Problem Statement

`.mcp.json` (project-scope MCP config in the repo root) already connects three
servers: `serena` (stdio), `github` (HTTP to the GitHub Copilot MCP API),
`context7` (HTTP to `mcp.context7.com`, migration to stdio
`@upstash/context7-mcp` planned). Each of them is external code that runs in
the context of Claude Code or goes over the network with operator credentials.
Until now no policy for versioning or transport selection had been
fixed: server versions could drift, local HTTP
binds were theoretically allowed, and there was no criterion for "which
external HTTP endpoint counts as trusted".

The triggers right now are two public incidents: **CVE-2026-27825
(MCPwnfluence, CVSS 9.1, February 2026)**, a supply-chain attack through a
compromised MCP server, and the **OX Security disclosure (April
2026)**, ten CVEs in the stdio transport of the Anthropic MCP SDK, including
local privilege escalation through an unauthenticated HTTP bind in
server-side components. Without an explicit policy, any future choice of an MCP
server in this project is implicit trust by omission.

The decision is architecturally significant per
`docs/principles.md#what-architecturally-significant-means-the-adr-trigger`: these triggers fire at
once. **(1) External integration contract**: the list of
trusted HTTP MCP endpoints and their authentication scheme is fixed. **(2)
Production-bound infrastructure**: `.mcp.json` is executed in the
orchestrator and hooks; a transport policy violation breaks governance.
**(3) A constraint that is hard to take back**: once the
`mcp-config-lint` job starts blocking CI, any loosening of the
allowlist must go through an ADR.

## Decision Drivers

* **Principle 3 — deterministic tooling before agents.** Versioning
  and the transport allowlist are a lint-level check (regex+jq), not
  semantics. There must be a mechanical gate, not "review reminders".
* **Principle 8 — antifragility by domain, 2-3× margin, not 1000×.**
  Personal dev tooling does not justify a container-orchestration runtime
  (Docker/Podman+ToolHive) for the sake of isolating trusted-by-operator
  servers. The threat model is supply chain (solved by pinned versions) and
  unintended network exposure (solved by the transport allowlist), not an
  active malicious insider in one's own dev loop.
* **Threat model phrased explicitly.** The attacks we actually
  mitigate: (a) supply chain through an unpinned `latest` tag (the resolver
  gets a compromised version tomorrow), (b) unintended network
  exposure of a local MCP server that accidentally listens on
  `0.0.0.0:port` without auth, (c) molasses-drift of HTTP endpoints, when
  "temporarily connected" external services accumulate in `.mcp.json`
  without a security review.
* **Attack surfaces that we do NOT close with this ADR.** Compromise
  of the Claude Code process itself; arbitrary code execution through
  prompt injection in MCP tool results; theft of tokens from
  `~/.claude/`; a targeted supply-chain attack on a pinned tag (the attacker
  gains access to the `oraios/serena` git repo and rewrites the existing tag
  `v1.2.0`). These risks require either containerization (out of scope per
  Principle 8) or otherwise unrelated controls.
* **Compatibility with existing ADRs.** ADR-0007 (read-only critics)
  and ADR-0020 (aggregates of `meta-pipeline`) say nothing about MCP. This
  ADR supersedes nothing; it formalises the MCP policy for the first time.

## Considered Options

* **Option A — Pin + stdio-default + allowlist + lint.** All servers in
  `.mcp.json` have a pinned version (git tag for `uvx --from
  git+https://...`, npm version for `npx`). Transport: stdio for
  locally executed servers; HTTP only for endpoints from an
  explicit allowlist (`api.githubcopilot.com/mcp/`). No
  unauthenticated local HTTP MCP. Mechanical enforcement is
  `bootstrap/scripts/check-mcp-config.sh`, wired into CI as
  `mcp-config-lint`. Quarterly CVE review via
  `docs/runbooks/mcp-quarterly-review.md`.
* **Option B — Pin + lint only; transport policy not fixed.**
  Same as A, but there is no transport allowlist: stdio and HTTP
  are both allowed, with no split into trusted-external and local. The lint
  checks only pinned versions.
* **Option C — Stacklok ToolHive containerization.** All MCP servers
  are launched through `thv` (ToolHive CLI) in OCI containers with a network
  policy. A container runtime (Docker or Podman) is mandatory on every
  operator machine. ToolHive acts as a sandbox proxy between Claude
  Code and the MCP servers; pinned versions are a side effect of OCI image
  digests.

## Decision Outcome

Chosen option: **Option A — Pin + stdio-default + external-HTTP
allowlist + mechanical lint, ToolHive evaluated-only.**

Three policies, each independently enforceable by `check-mcp-config.sh`:

1. **Version pinning (mandatory).** Every MCP server in `.mcp.json`
   must have an explicit version specifier:
   * stdio via `uvx --from git+...@<tag>` — `@<tag>` is mandatory;
   * stdio via `npx <package>@<version>` — `@<version>` is mandatory,
     `latest`/`*` are forbidden;
   * HTTP — a version pin does not apply, but the endpoint URL must be in the
     allowlist (see policy 2).
2. **Transport allowlist.** stdio is allowed without additional
   justification; HTTP only for endpoints from an explicit allowlist.
   The current allowlist (fixed in the `check-mcp-config.sh` constants and
   duplicated in `docs/runbooks/mcp-quarterly-review.md`):
   * `https://api.githubcopilot.com/mcp/` — GitHub Copilot MCP API,
     Bearer token in env.
   The allowlist is extended only through a separate ADR (or an amendment to
   this one) that records the new external endpoint and the rationale for
   trusting it.
3. **No unauthenticated local HTTP MCP.** Servers that bind to
   `localhost`/`127.0.0.1`/`0.0.0.0` without Bearer/API-key auth are
   forbidden in `.mcp.json`. A local MCP server must use
   stdio (its lifecycle is tied to the Claude Code process, there is no open
   port, no authentication burden). This closes the attack from the OX Security
   disclosure (April 2026): a local HTTP bind without auth allowed
   a neighbouring process on the same machine to call MCP tools of someone
   else's agent.

ToolHive (Option C) — **evaluated, not adopted.** Stacklok ToolHive
does cover a larger threat surface (network policy, image-digest
pinning, process isolation), but it requires a Docker/Podman runtime
on every operator machine and adds two levels of cognitive overhead
(`thv proxy add`, container debugging) for the sake of threat mitigations
that are not activated in a personal dev loop. Principle 8 is explicitly about
this case: a 2-3× margin is justified, a 1000× margin is not. Containerization
is reopened under Re-visit Trigger (see below) if the threat model
changes.

**An important precision about Context7:** after migration to stdio
(`@upstash/context7-mcp@2.2.4`) Context7 **does not stop calling its
external backend.** Stdio is the transport between Claude Code and the local
npm process; that process then makes HTTPS requests to
`mcp.context7.com`. The security argument for moving to stdio is about
the **Claude↔local process** channel (we close the unauthenticated
local-HTTP vector, the lifecycle is tied to the Claude Code process), and
**not** about isolation from Upstash. The wording in the runbook and README
must reflect this explicitly.

### Quarterly CVE review

Every quarter (January, April, July, October): runbook
`docs/runbooks/mcp-quarterly-review.md`. Checks:
* GitHub advisory database for each pinned MCP server.
* CVE search for `mcp` + the name of the transport library (Anthropic MCP SDK,
  fastmcp).
* The latest release of the pinned tag (if the pin lags far behind, estimate
  the upgrade cost).
* State of the allowlist endpoints (availability, schema changes,
  change of auth mechanism).
The runbook output is one of three entries in the session-log: "no findings",
"upgrade pin to <x>", "ADR-trigger: re-evaluate transport policy".

### Positive Consequences

* **Supply chain via unpinned `latest` is closed mechanically.** CI
  blocks the merge of a `.mcp.json` without a version specifier; the resolver
  will not silently get tomorrow's compromised version.
* **Local-HTTP-bind exposure is closed mechanically.** OX Security-class
  attacks cannot be reproduced in this repo without an explicit lint violation.
* **External-HTTP entropy is limited.** Any new external endpoint
  requires an ADR amendment, not "temporarily added to `.mcp.json`".
* **The threat model is written down explicitly.** What we close (supply chain
  via pin, local-HTTP exposure, drift), what we do NOT close (compromise of
  Claude Code, prompt injection from tool output, a targeted attack on a pinned
  tag). A future reader does not have to reverse-engineer the motivation.
* **The quarterly cadence is an explicit staleness marker.** If the runbook is
  not executed two quarters in a row, the ADR staleness audit sees it by itself.
* **Principle 3 is satisfied.** The policies are checked mechanically;
  agents are involved only for semantic review (`security-reviewer`
  looks at changes to `.mcp.json` through the prod-bound
  classification).

### Negative Consequences

* **The allowlist becomes a bottleneck.** Any new external HTTP MCP
  server is blocked until an ADR amendment. This is by design (entropy guard),
  but it creates a path with friction for legitimate, useful MCP services.
* **The quarterly review requires discipline.** If the operator skips a
  quarter, the allowlist drifts mentally ("it's probably safe"), and pinned
  tags accumulate known CVEs without an upgrade. There is no mechanical gate;
  for now this is an honor-only check. Mechanisation (a cron issue
  or a dashboard alert) will be a separate follow-up ticket after
  #137 is closed.
* **stdio via uvx/npx does not isolate the process from the FS and network.** A
  pinned version protects against supply chain through a tag, but **not**
  against malicious-in-tag (the attacker gained commit access and rewrote the
  contents of the pinned tag without changing its name; this attack level is
  above the threat model, but technically reproducible). Containerization
  (Option C) would close it; we deliberately do not.
* **Pinning Context7 to a specific npm version makes the upgrade policy
  the operator's duty.** Every 1-3 months, check for a semver bump with
  bug fixes; without the quarterly review the server accumulates security
  patches invisibly.
* **The `mcp-config-lint` CI job is a new failure surface.** If the job
  has a regex bug, a false positive will block a valid merge. The lint
  must be covered by a unit test (`tests/check-mcp-config.bats` or
  equivalent). This is a requirement for `/implement`.
* **The allowlist is duplicated in two places** (`check-mcp-config.sh`
  constants and the runbook). Drift between them is possible; the runbook must
  be marked as a documentation-only mirror, with the script as the source of
  truth. This is an explicit seam.
* **ToolHive remains an option, not an active control.** If a
  new MCP vulnerability of the "stdio process escape" class is published
  tomorrow, Option A will not protect against it, and the decision will have to be
  reopened urgently in favour of Option C under incident pressure instead of a
  planned migration.

## Pros and Cons of the Options

### Option A — Pin + stdio-default + allowlist + lint

* Good, because the three policy layers are independent and each closes its own
  attack class (supply chain via pin, local-HTTP exposure, external-HTTP
  entropy).
* Good, because enforcement is a deterministic bash script with
  `jq`+regex, without an LLM, per Principle 3.
* Good, because it requires no additional runtime (Docker/Podman) and
  works on any operator machine without preparation.
* Good, because the allowlist can be extended through an amendment ADR. That is
  a governance-friendly path, not "quietly added today, forgotten
  tomorrow".
* Good, because the Context7 stdio migration fits in without a separate
  policy: after the flip, stdio becomes the default and the HTTP route closes.
* Bad, because it does not close malicious-in-pinned-tag (the attacker
  rewrites the contents of the tag `v1.2.0`); it requires trust in the
  upstream repos `oraios/serena` and `upstash/context7-mcp`.
* Bad, because the quarterly review remains honor-only: there is no
  mechanical gate that the runbook was executed.
* Bad, because the allowlist is duplicated in the script and the runbook, which
  creates a drift risk.
* Bad, because a new legitimately useful external MCP service requires
  an amendment ADR, a path with friction rather than a fast path.

### Option B — Pin only, transport free

* Good, because there is less friction when adding new MCP servers;
  the operator simply pins a version and works.
* Good, because the lint is simpler, with a single check (regex for
  `@<version>`).
* Bad, because it does not close OX Security-class attacks (a local HTTP
  bind without auth remains legal in `.mcp.json`).
* Bad, because external-HTTP entropy is unbounded: tomorrow the
  operator connects `https://random-mcp-of-the-week.example/` without a
  governance step.
* Bad, because the threat model is vague: "we protect against supply chain"
  with no mention of network exposure is a false sense of completeness.
* Bad, because of Principle 1: "both transport options are good" is
  vagueness, not a decision.

### Option C — Stacklok ToolHive containerization

* Good, because a network policy at the OCI container level closes the
  unauthenticated local HTTP bind by construction (the container does not
  listen on the host network).
* Good, because image-digest pinning (`@sha256:...`) is a stricter
  form of pin than a git tag (it protects against malicious-in-tag).
* Good, because of process isolation: a compromised MCP server has no
  direct access to the operator's FS and `~/.claude/` without an explicit
  volume mount.
* Bad, because it requires a Docker/Podman runtime on every machine;
  on a Mac Mini 32 GB that is acceptable, but it is an extra maintenance layer
  (auto-start daemon, updates, debugging container network issues).
* Bad, because of the cognitive overhead: `thv proxy add`, OCI image
  publishing, debugging inside the container, log aggregation on top of
  container stdout. By Principle 8 all of this is a 1000× margin for a personal
  dev tool.
* Bad, because ToolHive is an early-stage project (Stacklok, 2025).
  Taking on the cost of its apk-evolution right now is entropy.
* Bad, because not all MCP servers have OCI images from upstream;
  for Serena (uvx-based) and Context7 (npm-based) we would have to build
  our own images, which adds a supply chain on top of a supply chain.

## Confirmation

After this ADR is accepted and implemented in `/implement`:

1. **`bootstrap/scripts/check-mcp-config.sh` exists**, uses
   `jq` to parse `.mcp.json`, and checks that:
   * every stdio server has `@<tag>` or `@<version>` (regex,
     non-empty, not `latest`, not `*`);
   * every HTTP server has a URL from the allowlist constant;
   * there are no servers with a `command` that binds to `localhost:port`
     without an `Authorization` env var.
   Exit code 0 is a pass; non-zero is a fail that names the server and
   the violated policy.
2. **The CI job `mcp-config-lint` exists** in `.github/workflows/` and
   runs `check-mcp-config.sh` on push/PR. PR checks show the
   status explicitly.
3. **A unit test for `check-mcp-config.sh` exists** (at minimum:
   bats or a python script with fixtures of `.mcp.json` variants: valid
   pin, missing pin, latest-tag, unallowed-HTTP-host, local-HTTP-
   without-auth). It covers every exit condition.
4. **`docs/runbooks/mcp-quarterly-review.md` exists** and describes the
   four-step check (advisory DB, CVE search, pin staleness,
   allowlist status) and the format of the session-log entry.
5. **`.mcp.json` is brought into compliance**: all three current servers
   (`serena`, `github`, `context7`) pass the lint. The Context7 migration
   to stdio (`npx @upstash/context7-mcp@2.2.4`) is done in this same
   PR (or in a parallel PR that refers to this ADR via
   `Implements docs/decisions/0028-mcp-transport-security.md`).
6. **The README is updated**: the "MCP Servers" section documents the policy
   (pinned, stdio-default, external-HTTP allowlist) and links to
   this ADR and to the runbook.
7. **AGENTS.md / CLAUDE.md are updated**: the `MCP servers` section contains a
   link to this ADR and to `check-mcp-config.sh`. It is acceptable to
   extend the current server table with a "transport" column (stdio /
   HTTP-allowlisted).
8. **Allowlist single-sourced.** The runbook says explicitly: "the source of
   truth is the `bootstrap/scripts/check-mcp-config.sh` const
   `ALLOWED_HTTP_HOSTS` (or equivalent); this section is a mirror, and on
   divergence the script is the source". Drift is automatically invisible, but
   the direction of truth must at least be declared.
9. **The statement about Context7 stdio + Upstash backend** is present in the
   runbook and (optionally) in the README: "stdio closes Claude↔local
   process; requests to Upstash remain HTTPS, isolation from Upstash is not
   a goal."
10. **Issue #137 is closed** via `Closes #137` in the commit of the final
    PR; the PR description refers to the ADR via
    `Implements docs/decisions/0028-mcp-transport-security.md`.

## Re-visit Trigger

Re-open this decision when **any one** is true:

* **A CVE is published for the stdio process-escape class in the MCP SDK.** If
  there is an attack of the class "a compromised stdio MCP server escapes the
  process boundary through ptrace/fd-passing/etc", pinning does not help and
  containerization becomes justified. Re-weigh Option C.
* **The allowlist has outgrown reasonable limits.** If the allowlist has
  accumulated four or more external HTTP endpoints (currently one,
  GitHub Copilot), management entropy grows. The next ADR
  reconsiders: treat each endpoint as a separate supplier with
  its own threat model, or introduce a "trusted vendor list" category.
* **ToolHive (or an equivalent) adds first-class support for uvx/
  npm as `command`.** Today, containerizing Serena/Context7
  requires self-built OCI images. If ToolHive moves from OCI image
  pinning to command-based with a built-in sandbox, Option C stops
  costing 1000× and a re-check is needed.
* **The quarterly review is skipped two quarters in a row.** If the operator
  in fact does not execute the runbook for two quarters, the honor-only
  mechanism does not work; what is needed is a mechanical gate (cron issue,
  dashboard alert) or an admission that the review is not needed.
* **A second MCP server outside the allowlist is really
  needed.** If within 6 months more than one new external endpoint
  had to be added to `.mcp.json`, and each required an
  amendment ADR, the friction becomes a signal. The next ADR
  revises the governance level for the allowlist (PR review with the label
  `mcp-allowlist`? a separate less-formal artifact?).
* **Anthropic / GitHub change the MCP transport API.** If the SDK
  publishes a new transport (for example, gRPC over UNIX socket with mTLS),
  the "stdio vs HTTP" policy becomes insufficient. The next ADR
  remodels the transport allowlist for the new set of options.
* **The threat model changes.** If the Mac Mini becomes a shared dev
  environment (other users on the same machine), or Claude
  Code starts running in a CI runner with a less trusted environment,
  or a SOC2/ISO compliance requirement appears, the Principle 8 margin
  is recalculated and Option C may become justified.

## Links

* GitHub issue #137 — MCP Transport Security problem statement and
  acceptance criteria.
* `docs/runbooks/mcp-quarterly-review.md` — quarterly CVE-review
  runbook, created in `/implement`.
* `bootstrap/scripts/check-mcp-config.sh` — mechanical lint, source
  of truth for the allowlist; created in `/implement`.
* `.mcp.json` (project-scope MCP config in the repo root) — the artifact
  that the lint validates; the place where `--scope project` writes the config
  per the Claude Code changelog.
* `docs/principles.md#3-deterministic-tooling-first-then-maybe-an-agent` —
  the basis for choosing a lint script over an agent check.
* `docs/principles.md#8-antifragility-by-domain-a-2-3x-margin-not-1000x` —
  the basis for rejecting Option C (ToolHive containerization).
* `docs/principles.md#1-vagueness-is-a-violation` — the basis for rejecting
  Option B (the "both allowed" transport policy without justification).
* `docs/principles.md#what-architecturally-significant-means-the-adr-trigger` — the three
  architectural-significance triggers active here.
* CVE-2026-27825 (MCPwnfluence, CVSS 9.1, February 2026) — supply
  chain through a compromised MCP server, the direct motivation for
  policy 1 (pinned versions).
* OX Security disclosure (April 2026) — ten CVEs in the Anthropic MCP
  SDK stdio transport, including unauthenticated local HTTP bind;
  the direct motivation for policy 3 (no unauthenticated local HTTP MCP).
* Stacklok ToolHive (`thv`) — the evaluated containerization
  alternative; not adopted per Principle 8. See Re-visit Trigger.
* `docs/decisions/adr-template.md` — MADR 4.0 format.
