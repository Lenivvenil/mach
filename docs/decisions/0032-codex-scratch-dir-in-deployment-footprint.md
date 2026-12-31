# 0032. Allow the Codex per-run scratch directory in the deployment footprint

* Status: accepted (2026-09-27, PR #338 merged)
* Superseded-by: ~
* Date: 2026-09-27
* Deciders: Lenivvenil (operator); draft by Claude
* Tags: installation, security

## Context and Problem Statement

ADR-0031 §3 closes the list of deployment writes outside the project. The machine layer of `setup/harness` checks Codex with two commands: `codex --version` and `codex login status`. Codex 0.157.0 creates the directory `~/.codex/tmp/arg0/codex-arg0<random suffix>/` with a `.lock` file already on `codex --version`. After an acceptance run where the machine layer called both commands, the symlinks `apply_patch`, `applypatch`, `codex-execve-wrapper` to the Codex binary were also left there. The acceptance test with a bare Claude therefore fails on the item "nothing changed outside `~/.claude`". The directory is not in the list of §3, and the Codex login cannot be checked without the real `~/.codex`.

## Decision Drivers

* The closed list stays closed. Every path in it is named and checked by a test.
* Checking that the second opinion is ready. The machine layer reports that Codex is installed and logged in before the first task, not in the middle of a review.
* The Codex config and keys are not touched. `~/.codex/config.toml` and `~/.codex/auth.json` stay outside the permission.
* The footprint does not accumulate. The permitted write does not grow with the number of runs.

## Considered Options

* **Option A.** Add one path to the list of §3, `~/.codex/tmp/arg0/`, the working directory of Codex itself.
* **Option B.** Do not run Codex during deployment. The Codex login becomes a manual `needs-manual` item without a check.
* **Option C.** A general exception. The working state of any program that the machine layer checks does not count as a deployment write.

## Decision Outcome

Chosen option: **Option A**, because it preserves both the closedness of the list and the login check. The directory belongs to Codex itself. Three runs of `codex --version` in a row in an empty `$HOME` leave one `arg0` directory, Codex replaces the previous one itself, so the footprint does not grow. The owner's machine already has such a directory. Option B loses the early message about an unready Codex, and the reduced mode of ADR-0031 §5 is discovered only at the first review. Option C opens the list for any future program without a named path, and the test stops catching a leak. The decision rests on `docs/principles.md §5`: the boundary is held by a closed list, not by trust in programs.

Clarification of ADR-0031 §3. An item is added to the list:

* the Codex working directory `~/.codex/tmp/arg0/`, which the machine layer's Codex checks create, if Codex is enabled in the config.

### Positive Consequences

* The acceptance test is strict again. Outside `~/.claude` it lets one named path through, and any other write, including one in `~/.codex`, fails it.
* The machine layer still checks the Codex login.

### Negative Consequences

* There is again no zero footprint outside `~/.claude`. The `arg0` directory appears on a machine where Codex has not been run before.
* The permission rests on the behaviour of Codex 0.157.0. If Codex starts accumulating directories or writing to another place, the test will fail, and a new decision will be needed.
* The test compares the path by prefix and does not check the contents of the directory.

## Pros and Cons of the Options

### Option A

* Good, because the list stays closed, there is one path and it is named.
* Good, because the Codex login check is preserved.
* Bad, because a write outside `~/.claude` appears in `$HOME`.
* Bad, because the permission is tied to the behaviour of one version of Codex.

### Option B

* Good, because nothing is written outside `~/.claude`.
* Bad, because an unready Codex is discovered only at the first review.
* Bad, because `codex --version` creates the directory too, so even the version check is lost.

### Option C

* Good, because it does not require a new ADR for every program.
* Bad, because the list stops being closed, and the test cannot tell working state from a leak.
* Bad, because the boundary rests again on discipline, which ADR-0031 moved away from.

## Confirmation

* After the ADR is accepted, a separate PR changes `tests/acceptance/deploy-bare.sh`: outside `~/.claude` the test lets through only paths with the prefix `.codex/tmp/arg0/` relative to `$HOME`. Any other write outside `~/.claude`, including `.codex/config.toml` and `.codex/auth.json`, fails item (e).

## Reversibility

The decision is lifted by a new ADR that removes the item from the list. The test then fails on the Codex directory again, as long as the machine layer runs Codex.

## Re-visit Trigger

* After three runs of `codex --version` in a row there is more than one directory in `~/.codex/tmp/arg0/`.
* Codex writes anything outside `~/.codex/tmp/arg0/` on `--version` or `login status`.
* Codex gets a setting that disables this directory. Then the item is removed from the list.

## Links

* Amends [0031](0031-project-scoped-plugin-two-layer-deploy.md): item 3 of the contract, the closed list of the footprint outside the project.
