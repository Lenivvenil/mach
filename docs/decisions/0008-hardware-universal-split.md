# 0008. Strict hardware-vs-universal layer separation

* Status: accepted
* Date: 2026-04-21
* Deciders: venil
* Tags: architecture, reproducibility, portability

## Context and Problem Statement

The first series of setup documents (`mac-mini-claude-code-setup-final.md` and others) mixed Mac-specific steps (Homebrew, LaunchAgents, Screen Sharing kickstart) with hardware-independent ones (agents, commands, hooks). This hurts reproducibility: when migrating to Linux in 2027 or adding a second machine, there is no single action that installs only what is portable.

## Decision Drivers

* Horizon to 2027: possible migration from macOS to Linux.
* Possibility of a multi-machine setup (MacBook Pro M4 + Mac mini 2018 + future ones).
* Pragmatic reproducibility: the hardware layer is done once every few years, universal for every new machine/user.
* GUI-dependent steps (Full Disk Access, Screen Sharing dialogs) fundamentally cannot be automated.

## Considered Options

* **Option A: One universal-setup.sh that platform-detects and does everything.** A magic script, simple on the outside.
* **Option B: Strict separation: `bootstrap/hardware/<platform>.md` as a manual runbook, `bootstrap/universal-setup.sh` only for universal.** The human goes through hardware by hand once.
* **Option C: Hybrid: `bootstrap/hardware/<platform>/install.sh` for the automated part + `manual-steps.md` for the GUI-dependent steps.** Two files per platform.

## Decision Outcome

Chosen option: **Option B**. GUI-dependent steps and the system secret store cannot be honestly automated without licence or security violations (for example, unlocking Keychain from a script requires a plaintext password). The hybrid (C) adds complexity without full automation. Option A hides the fact that part of it is not automated and creates a false expectation.

In concrete terms: `bootstrap/universal-setup.sh` starts by checking the `~/.config/claude-mini/platform.done` flag and refuses to run without it. The operator sets the flag by hand after going through the hardware runbook (read: "I confirm that I have completed the hardware setup").

### Positive Consequences

* Clean abstraction: every artifact is in one place, not two.
* macOS → Linux migration = a new hardware runbook + the same universal-setup.sh.
* The universal layer is testable: on a clean VM the setup can be checked without setting up the whole system.
* The documentation is honest: "Full Disk Access cannot be automated" is said explicitly, not hidden behind a script that needs a click anyway.

### Negative Consequences

* The first pass requires reading a long hardware runbook (not "just run the script").
* The hardware vs universal split is a judgement. There is a grey zone (for example, the `gh` CLI — hardware or universal? The CLI itself is universal, but installing it through brew is hardware).
* Documentation grows: one hardware runbook per platform.

## Confirmation

Reproducibility test: on a clean macOS VM after the hardware runbook, `./bootstrap/universal-setup.sh --install` finishes with exit 0 and `./bootstrap/universal-setup.sh --check` shows no drift.

Migration test (future): whether Venil can run universal-setup.sh on a new Linux device and get a working Claude stack after going through the linux-debian.md hardware runbook.

## Re-visit Trigger

* Claude Code gets a cross-platform declarative setup (for example, a yaml declaration of what must be in `~/.claude/`).
* A production-ready infrastructure-as-code tool appears that covers the GUI-dependent steps (Ansible + osx modules + workarounds).
* Multiple platforms (>3 hardware runbooks) — then reconsider whether to merge at least part of them through IaC.

## Links

* `../architecture/layers.md` — the detailed cut-off rule
* `bootstrap/universal-setup.sh`
* `bootstrap/hardware/mac-mini-2018.md`
