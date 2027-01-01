# 0033. Define Done by the checks of the feature skill

* Status: accepted (2026-09-27, PR #342 merged)
* Superseded-by: ~
* Date: 2026-09-27
* Deciders: Lenivvenil (operator); draft by Claude
* Tags: pipeline, review, governance

## Context and Problem Statement

`docs/principles.md` (the Definition of Done section) and `.github/pull_request_template.md` require v1 steps that do not exist in v2. These are `/review`, `adversarial-critic` inside it, a `type:deferred-review` issue, the 80% coverage threshold and a check by `docs-reviewer` and `reliability-reviewer` on `bootstrap/` paths. The advisor section requires two advisor calls on a non-trivial task. The Operational rules section refers to `/review` and requires a weekly `/gate-audit`. The sections refer to runbooks in `docs/history/`. ADR-0031 allowed editing only §5–7 in the principles, so P9 changed the paths in these sections, while the content stayed from v1. In v2 the work from issue to PR is driven by the `feature` skill (`plugin/skills/feature/SKILL.md`, steps 4–7). It has the project checks, the comparison with acceptance criteria, critics by the touched paths and Codex. The two-layer review filter of ADR-0023 (`verify.sh`, then LLM critics) went to `docs/history/` together with `/review`.

## Decision Drivers

* One source for what "done" means. The PR template and the principles do not require a step that is not in the skill, and the skill does not run a check that is not in the template.
* Every requirement names the failure it prevents. A requirement without such a failure is not carried over.
* The PR author sees in the template what they actually have to attach.
* A rule about checks does not refer to a mechanism that does not exist.

## Considered Options

* **Option A.** Done is defined by steps 4–7 of the `feature` skill. The PR template repeats the PR contents from step 7. The section on the ADR trigger stays. The section on two advisor calls is removed. ADR-0023 is superseded by this decision.
* **Option B.** The sections stay as a v1 record with a note in the heading. The PR template does not change.
* **Option C.** A separate Done checklist for v2 is written in the principles, and the `feature` skill refers to it.

## Decision Outcome

Chosen option: **Option A**, because only it gives one source (driver 1). Option B leaves requirements for non-existent steps in the template, and the PR author either ticks false checkboxes or erases them by hand. Option C gives two texts about the same thing, and they diverge, as `feature.md` and the installer diverged in ADR-0018. The decision rests on `docs/principles.md §3`: project checks are run with the project's commands, and critics are added after them.

Contents of the decision.

1. **Definition of Done.** A change is done when steps 4–7 of the `feature` skill are completed and their result is attached to the PR, CI is green, and the owner has merged the PR. The principles section names these conditions and refers to the skill. It does not keep a list of its own.
2. **PR template.** The template sections are as follows. What & Why with `Closes #N` and a link to the ADR, if there was one. A table of acceptance criteria (covered / partial / missing). Project checks with the result. The review outcome, that is, which critics and Codex were run, what was accepted, what was rejected and why. What is left to the owner.
3. **ADR trigger.** The section stays as it is in content. The link to the runbook in `docs/history/` is removed, the section itself becomes the source.
4. **Advisor.** The section "non-trivial task (trigger for advisor × 2)" is removed. No failure prevented by two mandatory calls is named in v2. The advisor remains a tool that the model calls at its own discretion.
5. **ADR-0023** gets the status superseded by 0033. Layer 1 in v2 is the project's commands in step 4 of the `feature` skill, layer 2 is the critics and Codex in step 6.
6. **Operational rules.** The rule "deterministic tooling before LLM checks" stays and refers to the order of steps in the `feature` skill (step 4 before step 6). The rule on the ROI of checks with a weekly `/gate-audit` is replaced by an entry condition. A check, a step or a prompt item is added to the harness only if the error it prevents is named. There is no weekly audit.
7. **There is no `issue` skill.** A task is recorded through `gh issue create` and the templates in `.github/ISSUE_TEMPLATE/`. The ticket audit `audit-pass`, which applied the two-layer scheme of ADR-0023 to tickets, is not carried over.

Clarification of ADR-0031. The sections Definition of Done, ADR trigger, advisor trigger and Operational rules are permanently added to the allowed edits of `docs/principles.md`. The other sections are still edited only through an ADR.

### Positive Consequences

* The PR template requires only what the `feature` skill does and attaches.
* The principles no longer contain links to `docs/history/` runbooks as if they were in force.

### Negative Consequences

* Without an audit, a check that has stopped catching errors stays until someone notices it in review.
* The 80% coverage threshold goes away. Coverage is checked only if the project's own commands check it.
* A PR put together without the `feature` skill fills in the template by hand. The honesty of the acceptance table is checked only by the owner when merging.
* Changing the steps of the skill requires editing the PR template in the same PR. This rests on review, there is no test that they match. An omission will surface as a template item that the skill does not fill in.

## Pros and Cons of the Options

### Option A

* Good, because there is one source, and the template matches what the skill does.
* Good, because requirements without a named failure go away.
* Bad, because the coverage threshold disappears for projects whose own commands do not set it.
* Bad, because the match between the template and the skill rests on review.

### Option B

* Good, because nothing changes, and there is no new text to review.
* Bad, because the template requires `/review` and `type:deferred-review`, which do not exist.
* Bad, because an agent reading the principles gets v1 rules as if they were in force.

### Option C

* Good, because Done can be read in the principles without going to the skill.
* Bad, because two texts about the same thing diverge at the first edit of the skill.

## Confirmation

* After the ADR is accepted, a separate PR edits `docs/principles.md`, `.github/pull_request_template.md` and ADR-0023 (status superseded, `Superseded-by: 0033`). After it the checks are as follows.
  * `grep -nE 'docs/history|/review|/codex-review|deferred-review|adversarial-critic|docs-reviewer|reliability-reviewer|80%|advisor × 2|gate-audit' docs/principles.md .github/pull_request_template.md` finds nothing.
  * `grep -c '^- \[ \]' .github/pull_request_template.md` prints 0. The template asks for a report, not for checkboxes.
  * The template has the headings of the sections from item 2, one per section.
* The first PR put together by the `feature` skill after this fills in the template without empty or false items.

## Reversibility

The decision is lifted by a new ADR. The v1 texts are in `docs/history/docs/runbooks/`, they can be brought back by copying.

## Re-visit Trigger

* The `feature` skill changes the contents of the PR, while the template stays the same. Then a test for the match is needed, not review.
* In a project on the harness, a PR is merged where a missed check would have been found by the coverage threshold. Then the threshold comes back as a config item.

## Links

* Supersedes [0023](0023-two-layer-review-gate.md).
* Amends [0031](0031-project-scoped-plugin-two-layer-deploy.md): the list of allowed edits of `docs/principles.md`.
* Related: [0029](0029-nine-principle-hardened-revision.md) (principles), [0018](0018-per-project-command-installation.md) (divergence of copies).
* `docs/port/followups.md`: «No `issue` skill in P5», «DoD in principles.md and the PR template still describe v1».
