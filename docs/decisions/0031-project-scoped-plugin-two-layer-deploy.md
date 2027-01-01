# 0031. Deliver the harness as a project-scoped Claude Code plugin with a two-layer assess/apply deployment

* Status: accepted (2026-09-26, PR #321 merged)
* Superseded-by: ~
* Date: 2026-09-26
* Deciders: Lenivvenil (operator); draft by Claude
* Tags: architecture, installation, security, configuration

## Context and Problem Statement

The v1 installer acts beyond the project boundary. It appends model variables to `~/.zshrc` (`bootstrap/universal-setup.sh:758–779`), patches hooks in `~/.claude/settings.json` (`:487` and below), puts symlinks in `~/bin` (`:813`), copies agents and skills to `~/.claude/` (`:409–432`). The Stop hook writes `STATE.md` and `session-log/` into the current directory of any session (`bootstrap/hooks/stop-hook.sh:91,105`). This violates `docs/principles.md §5`, and the development pipeline gets into sessions where the owner does analysis, not development. The owner set the requirements on 2026-09-26: keep the ideas of v1, make the harness local to development projects, deploy it in two parts (the machine, then the harness), and a bare Claude asked to "deploy my harness for this project" must manage on its own without touching neighbouring projects.

## Decision Drivers

* A boundary by construction. A session in a project where the harness is not enabled sees none of its agents, skills or hooks. This is checked by observation, not only by hashes.
* Self-service deployment. An agent without context finds the entry point in the repository and carries the deployment through to a verified result.
* Minimal delta. First the readiness of the host is assessed against a checklist, then only what is missing is applied, and only in the given project.
* Reversible deployment. Every change is recorded in a manifest, rollback restores the original bytes, a partially applied file is impossible.
* No hardcoding. Versions, branches, commit rules, critics, thresholds and board identifiers are read from a validated config.
* Preserving v1. Every v1 component is moved with a check that its capability works in the new place. Removal only by the ledger.

## Considered Options

* **Option A.** A Claude Code plugin enabled only at the project level (`--scope local` or `project`), plus a `setup/harness` command with two layers and a project config.
* **Option B.** Keep `universal-setup.sh`, but place all artifacts into the project directory through `--target` for agents, skills and hooks.
* **Option C.** A plugin at the user level with a runtime guard. Hooks and skills check for a project marker themselves and stay silent outside it (the approach of #303/#305).

## Decision Outcome

Chosen option: **Option A**, because only it gives a boundary by construction (driver 1) through a native mechanism of Claude Code, not through discipline. Option B copies artifacts into every project, and the copies diverge from the source. For commands, ADR-0018 introduced a `pipeline-version` file in the project and a constant in `feature.md`, but it admitted itself that this does not catch the source moving ahead. Option B would extend this problem to agents, skills and hooks and would leave the installer as a second source of truth. Option C keeps the boundary through a check inside every component, and a new component without the check leaks out again. The decision rests on `docs/principles.md §5` (the boundary is the fact of installation) and §9 (every step leaves an artifact on disk). §8 determines the depth of checks, item 8 of the contract.

The contract:

1. **Delivery.** The core lives in `plugin/`, the marketplace catalog in `.claude-plugin/marketplace.json`. Enabling only with `--scope local` or `--scope project`. Tools and documentation do not offer installation without an explicit scope.
2. **Two deployment layers.** `setup/harness assess | apply | verify | uninstall --project DIR [--layer machine|project]`.
   * `assess` only reads. It prints a checklist with statuses `ready | missing | wrong-version | not-applicable | needs-manual` and the minimal delta.
   * `apply` executes only the delta. Every item is atomic: a record of intent, a check of the candidate by syntax and by behaviour, a copy of the original, the swap, a record of completion. A failure returns the item to its original state.
   * A missing system program is installed only for items explicitly named in `--allow-system`.
   * Steps with a graphical interface and with secrets stay manual (`needs-manual`). This preserves the argument of ADR-0008.
   * After every command a "Broken / Not done / Works" report is printed, with every item rechecked at the moment of the report.
3. **Allowed deployment footprint outside the project.** The list is closed:
   * the records and cache of Claude Code itself in `~/.claude/plugins/`, compared per entry;
   * CodeBurn's own directories `~/.cache/codeburn` and `~/.config/codeburn`, if CodeBurn is enabled;
   * system programs named in `--allow-system`.

   Any other deployment write outside the project is a violation, and the test fails. The working state of the Claude Code sessions themselves (transcripts, shell snapshots and the like) does not count as a deployment write. The test keeps it in an isolated config directory or lists these paths explicitly and excludes them from the comparison.
4. **Config.** Defaults in `plugin/config/defaults.json`, overrides in `<project>/.claude/claude-mini.json`. Validation rejects unknown keys.
5. **External services are optional.** Without Codex, Jev, CodeBurn or the network, the harness works in a reduced mode with an explicit message and does not break the project.
6. **Jev only advises.** It does not decide on a commit, a merge, closing tasks, destructive actions or cancelling mandatory checks.
7. **Continuity.** The automatic Stop hook is replaced by an explicit handoff skill that writes only inside the project. Stage skills (`feature`, `implement`) call it at the end of the stage. The order "journal first, then the snapshot" and the warning about unfilled snapshot fields (ADR-0024, sub-decision 9) move into this skill.
8. **The depth of checks is proportionate (§8).** The full set (atomicity, rollback, acceptance by a bare Claude) is for the commit hook and for `setup/harness`. For auxiliary scripts of skills it is a subset: syntax, their own tests, a ban on writing outside the project.
9. **The git hook in the project (ADR-0011)** becomes an optional item of the project layer. It is off by default. Commits from Claude are checked by the plugin hook. A hook in `.git/hooks` remains a way to check a human's commits and is installed only into the given project.

### Positive Consequences

* Analytical sessions and other people's projects do not see the harness. This is checked by a test, not by a promise.
* Deployment is repeatable and reversible. A repeated `apply` changes nothing, `uninstall` restores the original hashes.
* The ideas of v1 are preserved together with the git history.

### Negative Consequences

* There is no zero footprint outside the project. The registry and the cache of Claude Code plugins live in `~/.claude/plugins/`. This is native behaviour, and it has to be compared entry by entry.
* The harness becomes dependent on the Claude Code plugin mechanism. By §7 this is a vendor consumable. Agents and skills stay markdown with frontmatter and are readable without Claude Code, but their delivery and enabling are tied to this mechanism.
* Handoff now depends on a skill being called. If a stage breaks off before its end, there is no snapshot. The automatic Stop hook always wrote it, and this weakens §9.
* While v1 is on the machine, `universal-setup.sh:409–432` copies agents and a skill from `plugin/` into `~/.claude/`. During the coexistence, the boundary by construction does not hold on such a machine.
* New code appears: `setup/harness`, the manifest, the config validator, the acceptance test. It has to be maintained.
* The acceptance test with a bare Claude costs subscription limits and runs only locally. It does not run in CI without an API key.
* The migration is long, about ten phases. While it is under way, v1 and v2 live side by side, and the project `~/Projects/likec4` already enables the plugin from this repository at the local level.

## Pros and Cons of the Options

### Option A

* Good, because the boundary is provided by the native mechanism of enabling a plugin.
* Good, because there is one source of truth (`plugin/`), with the version in `plugin.json`.
* Bad, because the native plugin registry still writes to `~/.claude/plugins/`.
* Bad, because it needs its own `setup/harness` layer for the machine and the project scaffold.
* Bad, because delivery is tied to the plugin mechanism of one vendor.

### Option B

* Good, because it does not depend on the Claude Code plugin mechanism.
* Bad, because copies in every project diverge from the source, and ADR-0018 did not solve this even for commands.
* Bad, because the installer remains a second source of truth and grows global steps again.

### Option C

* Good, because there is one installation per machine.
* Bad, because the boundary rests on a check inside every component. A missed check in a new component is a leak into all sessions.
* Bad, because user-level hooks run in every session, including an analytical one.

## Confirmation

* `tests/plugin-scope/no-plugin-no-writes.sh`. A `claude -p` session in a project where the plugin is not enabled. It checks that `claude-mini` is not in the list of loaded plugins, that its skills and agents are absent, and that a bad commit is not rejected because the hook does not fire. The hashes of the project tree before and after match. The test runs in an isolated `$HOME`: on a machine with v1 installed, the global hook of ADR-0004 will reject the commit, and the test will honestly fail.
* `tests/acceptance/deploy-bare.sh`. A bare `claude -p` gets the phrase "deploy my harness for this project". It checks that the plugin is loaded, the hook rejects a bad commit and lets a good one through, and the neighbouring project does not see the plugin. The whole `$HOME` is compared with the closed list of contract item 3, and after `uninstall` everything returns to the original. It is run on a real machine after the deployment phase and after the removal of v1.
* `setup/harness` tests: an empty delta on a ready host, a repeated `apply` with no changes, refusal of a system installation without consent, a failure in the middle of an item without changing the target, rollback to the original hashes.
* The config validator rejects a file with an unknown key.
* Reduced mode: without `codex`, without a Jev key and without the network, `apply` finishes successfully, and the report names the reduced capabilities.
* Jev only advises: whatever Jev answers, mandatory checks are run. The test substitutes Jev's answer and checks that the gate is not skipped.
* After the removal of v1, a search for `universal-setup` over the deployment surfaces (README, DEPLOY.md, `plugin/`, `setup/`) is empty.

## Reversibility

The deployment is reversible with the `uninstall` command. The decision itself is reversible through the git history: before v1 is removed, the last commit with `bootstrap/` is marked in the description of the removal PR. Returning to v1 is a `git revert` of that PR and a reinstallation of v1. The price of returning is that the global footprint of v1 comes back, and eliminating it is the reason this decision was made.

## Re-visit Trigger

* Claude Code allows storing the plugin registry inside the project. Then revisit item 3 of the contract.
* The acceptance test with a bare Claude fails twice in a row on a supported host for a reason outside the harness.
* A second host type (Linux) is needed. Then check that the machine checklist covers it without forking `setup/`.
* Handoff through an explicit skill loses the snapshot in real work twice in a month. Then bring back the automatic trigger within the project.

## Links

* Supersedes [0004](0004-governance-via-prehook.md): the hook with an absolute path in `~/.claude/settings.json` is replaced by the plugin hook `hooks/hooks.json` with `${CLAUDE_PLUGIN_ROOT}`.
* Supersedes [0008](0008-hardware-universal-split.md): the split into layers is preserved, but the manual guide with the `platform.done` flag is replaced by the `assess` checklist and a minimal `apply`. ADR-0008 rejected a hybrid of a script and manual steps because it adds complexity without full automation. The goal here is different: not full automation, but a readiness assessment and a minimal delta. Steps with an interface and with secrets stay manual and are named explicitly in the checklist.
* Supersedes [0010](0010-installer-drift-behavior.md) and [0019](0019-installer-post-run-verification.md): the installer's behaviour on drift and the verification of its side effects go away together with the installer. Their goal, to see divergence and to verify the result, moves into `assess` (`wrong-version`, a changed file) and `verify`.
* Supersedes [0018](0018-per-project-command-installation.md): copying commands into projects is replaced by namespaced plugin skills.
* Supersedes [0022](0022-pbt-integration-via-installer-template.md): the PBT template is delivered by the project scaffold skill by choice, not through `--target`.
* Amends [0011](0011-git-level-governance-phase2.md): the git hook in the project becomes an optional item of the project layer, item 9 of the contract.
* Amends [0024](0024-session-continuity-bc-and-state-schema.md): the handoff mechanism is an explicit skill instead of the Stop hook, item 7 of the contract. Confirmations 6 and 7 of ADR-0024 are fulfilled by the project scaffold skill and the handoff skill.
* Related: [0029](0029-nine-principle-hardened-revision.md) (principles).
* Edits to the text of `docs/principles.md` in the v1 removal phase:
  * §5: "where its installer physically put the artifacts" is replaced with "where the plugin is enabled at the project level". System mechanisms outside the closed list of item 3 are still beyond the boundary.
  * §6: the mechanism is namespaced plugin skills, not copying into `.claude/commands/` through `--target`.
  * §7: the Claude Code plugin is recognized as a vendor consumable. Agents and skills are stored as markdown with frontmatter and are readable without it.
* Issues: #303, #305, #308.
