# 0034. Rename the project, plugin and marketplace to MACH

* Status: accepted (2026-10-04, PR #362 merged)
* Superseded-by: ~
* Date: 2026-10-04
* Deciders: Lenivvenil (operator); draft by Claude
* Tags: governance, plugin, deploy

## Context and Problem Statement

Claude Code 2.1.289 rejects the plugin name `claude-mini`: `claude plugin validate plugin --strict` says that the name is reserved, because a third-party plugin cannot start with `claude-`. CI passes only because it pinned version 2.1.283 (`.github/workflows/ci.yml:111`). The very first bump of this version makes CI red for every PR. The project is public, under MIT, and is meant for users other than the owner, so the name has to be international and short. The owner has their own name for this theme: MACH, Managed AI-Assisted Change. In spring 2026 there were two private repositories with the methodology under it (`Lenivvenil/mach`, `Lenivvenil/mach-1`), without an implementation.

## Decision Drivers

* `claude plugin validate plugin --strict` passes on the current version of Claude Code, and the version pin in CI can be raised.
* One name for the repository, the plugin, the marketplace, the commands and the files in deployed projects. Two names for one thing confuse the user and diverge in the documentation.
* Deployed projects (Mac mini, likec4) move to the new name with a single `setup/harness apply` command, without editing files by hand.
* The name is understandable without Russian context and is not taken among harnesses for Claude Code.

## Considered Options

* **Option A.** Everything becomes MACH: the repository, the plugin, the marketplace, the project config file, the state directory, the environment variables. `setup/harness apply` moves the old entries of a deployed project to the new ones. The old repositories `mach` and `mach-1` are archived.
* **Option B.** Only the plugin and marketplace names change to `mach`. The repository, the `claude-mini.json` config, the state directory and the variables keep the old name.
* **Option C.** A new invented word instead of MACH, for example `jig` or `stanok`.

## Decision Outcome

Chosen option: **Option A**, because only it gives one name (driver 2). Option B removes the CI breakage, but leaves the user with a `mach` plugin that reads `.claude/claude-mini.json`, and this is the same confusion of two texts about one thing that is described in ADR-0033. Option C was rejected by the owner: MACH already carries the meaning of the project, while `jig` is taken by a console agent and `stanok` is not understandable outside the Russian language.

Contents of the decision.

1. Names. The repository `Lenivvenil/mach`. The plugin `mach`, the marketplace `mach`, the identifier `mach@mach`, the commands `/mach:feature` and so on. The expansion in the README: "MACH — Managed AI-Assisted Change". The README has one line saying that the project is not related to the MACH Alliance (Microservices, API-first, Cloud-native, Headless).
2. Files in a deployed project. `.claude/claude-mini.json` becomes `.claude/mach.json`. The state directory and the intent journal `claude-mini/` become `mach/`, the run directory `.claude-mini-run` becomes `.mach-run`. The entries `enabledPlugins["claude-mini@claude-mini"]` and `extraKnownMarketplaces["claude-mini"]` are replaced with `mach@mach` and `mach`.
3. The environment variables `CLAUDE_MINI_*` become `MACH_*`. The Keychain item for tests `claude-mini-test-oauth` becomes `mach-test-oauth`.
4. Migration. `setup/harness apply` finds the old entries from item 2 and moves them to the new ones in the same transaction as the other items, with a record in the intent journal. `uninstall` removes both the old and the new entries that the harness put in place. The plugin reads only the new names. If the project has the old config and no new one, the commit hook refuses with the text: run `setup/harness apply`. There is no permanent reading of the old names: there are two deployed projects, and the fallback path would stay in the code forever.
5. The order on GitHub. The old `Lenivvenil/mach` is renamed to `mach-framework-2026` and archived. `mach-1` is archived. Then `Lenivvenil/claude-mini` is renamed to `Lenivvenil/mach`. GitHub redirects the old addresses, so permanent links to commits in `docs/history/` and the ADRs keep working.
6. What does not change. Accepted ADRs are not edited (rule 4 of AGENTS.md), the old name in them and in `docs/history/` stays as a record of the past. The methodology texts from the old repositories are not moved into this repository.
7. Local copies. The `~/projects/claude-mini` directory on the owner's machines is renamed to `~/projects/mach`, and the remote is reconfigured to the new address. The steps are described in DEPLOY.md.

### Positive Consequences

* The Claude Code version pin in CI can be raised again.
* One name in all the places where the user sees it.
* Moving a deployed project is done with the same command as deployment.

### Negative Consequences

* About 190 mentions of the old name outside `docs/history/` and `docs/decisions/` change in one PR, and its review is heavier than usual.
* A user who does not run `apply` after the update will get a refusal from the commit hook until they run it.
* A search for "MACH framework" returns the MACH Alliance first. The line in the README removes the confusion only for those who got as far as the README.
* Claude Code memory is tied to the project path. After the directory is renamed, the notes from `~/.claude/projects/-Users-venil-projects-claude-mini/` have to be moved by hand.

## Pros and Cons of the Options

### Option A

* Good, because there is one name everywhere.
* Good, because the migration goes through the existing transaction mechanism of `setup/harness`.
* Bad, because of the large PR and a one-off step for every deployed project.

### Option B

* Good, because the PR is small, deployed projects are hardly touched.
* Bad, because the `mach` plugin reads `claude-mini` files, and the documentation is doomed to explain two names.

### Option C

* Good, because a new word can be chosen that is certain to be free.
* Bad, because the ready meaning of MACH is lost, and the free words that were checked are either taken in meaning or not understandable outside the Russian language.

## Confirmation

* `claude plugin validate plugin --strict` passes on the current version of Claude Code, and the pin in `.github/workflows/ci.yml` is raised to it.
* `git grep claude-mini -- . ':!docs/history' ':!docs/decisions'` finds only the migration code from item 4 and its tests.
* `tests/setup/run.sh` checks the migration of a project with the old entries and `uninstall` after the migration.
* The mode B acceptance on the Mac mini passes after the rename. likec4 works with `mach@mach`.
