---
name: adr-author
description: Write an ADR in MADR 4.0 through a short interview. Use for /adr, "new decision", "architectural decision record", only for architecturally significant decisions by the project's own rules.
---

# ADR author skill

## When to invoke

Invoked as `/mach:adr-author`, or when the operator says (in English or Russian):
- "нужен ADR"
- "зафиксируем решение"
- "создай новое архитектурное решение"
- "architectural decision record"
- "record this decision as an ADR"

## Hard prerequisites

Before starting, verify:

1. Issue linked (`gh issue view` returns the issue).
2. Decision is architecturally significant by the project's own criteria (`AGENTS.md` or an ADR trigger doc; otherwise the list in the `plan` skill). If not, say "This is a plan, not a decision" and suggest `mach:plan`.

## The seven-step interview

Conduct sequentially. Do not skip. Do not let operator shortcut. Ask in the language the operator writes in.

### Step 1: Context (why now?)

Ask:
> What exactly is happening that needs a decision now? Not the history but the trigger: what makes you take this decision at this moment?

Two-to-four sentences. Write as-is into Context section.

### Step 2: Decision Drivers

Ask:
> Which forces determine the choice?

If there is only one driver, say so: this may be a task, not a decision.

### Step 3: Considered Options

Ask:
> Which options did you really consider? Strawmen do not count. If leaving things as they are is a real option, include it.

For each option:
> Say in one sentence what it is, so that someone understands it six months from now.

If an option looks obviously wrong or a strawman, PUSH BACK:
> "This looks like a strawman. What exactly is bad about it, and why did you include it? If it is really unrealistic, replace it with a true alternative."

### Step 4: Pros and Cons per option

For each option, ask:
> What is good about it and what is bad? If an option has no cost, the cost has not been found yet.

### Step 5: Decision Outcome

Ask:
> Which option do you choose, and why? The rationale must refer to the Decision Drivers.

If the project has written principles or rules (`AGENTS.md`, `docs/principles.md`), cite the ones the choice relies on.

### Step 6: Positive/Negative Consequences

Ask:
> Positive consequences and negative ones. If there are no negative ones, you are talking yourself into it, not deciding.

### Step 7: Confirmation + Re-visit Trigger

Ask:
> **Confirmation:** How will we know that the decision was right? Name a mechanism: not "we will keep an eye on it" but "check X once a week, threshold Y".
>
> **Re-visit Trigger:** Under which falsifiable condition is the decision revisited? If you cannot name one, it is not a decision but a dogma.

## Output

Write `docs/decisions/NNNN-<slug>.md` from the project's `docs/decisions/adr-template.md` if it has one, else from `${CLAUDE_PLUGIN_ROOT}/skills/adr-author/templates/adr-template.md`. NNNN from `${CLAUDE_PLUGIN_ROOT}/skills/adr-author/scripts/next_adr_number.sh`.

## Hand-off

After writing:

> The draft ADR is in `docs/decisions/NNNN-<slug>.md`. Next step: `@agent-adr-reviewer docs/decisions/NNNN-<slug>.md`. If the reviewer approves: `git checkout -b adr/NNNN-<slug> && git commit && gh pr create --label type:adr`.

## Hard rules

- Do NOT skip steps, even when the operator is in a hurry.
- Do NOT write for the operator. If the operator answers in generalities, ask again.
- Do NOT reduce the interview to filling in a template. The point of the skill is the quality of thinking, not the form.
