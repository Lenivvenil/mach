# Runbook: Friday maintenance

## Once a week (Friday evening or on Saturday)

### 1. Health check

Run the command for every project where MACH is enabled.
```bash
~/projects/mach/setup/harness verify --project ~/projects/<project>
```

It checks both layers. On the machine these are the programs git, python3, jq, claude, gh, codex, node and the login to gh, claude and codex. In the project these are the enabled plugin and the lines in git exclude. Exit code 0 means everything is ready, and code 5 means a mandatory item is not ready. The report gives the cause and the way to fix it in the sections "Broken" and "Not done", which with `output.language: ru` are called «Сломано» and «Не сделано». Deal with it right away, do not put it off.

Setup does not check the Mac mini services, so look at them separately.
```bash
launchctl list | grep -iE 'tmux|plex|transmission|caffeinate'
```

### 2. Backlog grooming

In active projects:
```bash
cd ~/projects/<project>
claude
# inside Claude, in a project with the MACH plugin enabled:
/mach:backlog-review
```

The `backlog-groomer` role will propose a grooming: duplicates, priorities, stale tasks. Only the commands you approved are executed.

### 3. Project health

In every active repo:
```
/mach:project-health
```

The report arrives in the chat. Check the thresholds:
- Review cycle time P90 < 48h
- Open issues P90 age < 60 days
- Open ADRs < 3

Above that is a red flag. Open an issue "housekeeping: address backlog staleness".

### 4. Dependency updates

For every repo:
```bash
gh api repos/{owner}/{repo}/dependabot/alerts \
    --jq '.[] | {severity: .security_advisory.severity, package: .dependency.package.name}'
```

HIGH/CRITICAL → action the same week.

### 5. Claude Code / Codex updates

```bash
# the Claude Code version on the machine and the version pinned in CI
claude --version
grep -o 'claude-code@[0-9.]*' ~/projects/mach/.github/workflows/ci.yml
```

If the version on the machine is newer than the pinned one, run `claude plugin validate plugin --strict` and the tests from `AGENTS.md` in a MACH clone. A new Claude Code version has already broken the harness once, when 2.1.289 forbade plugin names starting with `claude-` (ADR-0034). If everything is green, raise the version in `ci.yml` in a separate PR `chore(ci): pin Claude Code <version>`. If it is red, open an issue with the output of the check. Until it is closed, the plugin may work incorrectly on this version, and it is better not to update Claude Code on the other machines.

```bash
# Codex
npm outdated -g @openai/codex
npm update -g @openai/codex 2>/dev/null

# mise runtime
mise upgrade
```

### 6. macOS updates

```bash
softwareupdate -l
```

If there are updates, install them carefully through the GUI (not over SSH during a critical session).

### 7. Disk space check

```bash
df -h /
du -sh ~/Movies ~/Downloads ~/.npm 2>/dev/null
```

Plex and Transmission can quietly eat up the disk.

### 8. Backup verification

- [ ] age private key is backed up in Apple Passwords / Notes
- [ ] iCloud Keychain is syncing (check from another Apple device)
- [ ] All important repos are pushed to origin

### 9. Retrospection (optional)

In `~/notes/weekly-YYYY-WW.md`:
- What worked
- What did not work
- What I will try next week

You can ask Claude to put together a skeleton:
> Based on the git log for the week across all repos in ~/projects/, write a retrospective in ~/notes/weekly-YYYY-WW.md.
