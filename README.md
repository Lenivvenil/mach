# MACH

**Managed AI-Assisted Change: a Claude Code plugin that keeps an agent's work reviewable.**

Claude Code writes code quickly. It also writes commits that nobody can read later, plans that no one checked, and decisions that live only in a chat. MACH adds the missing process to one project at a time:

- a hook that refuses a `git commit` whose subject breaks [Conventional Commits](https://www.conventionalcommits.org/) and tells Claude why
- skills that take an issue through plan, decision record, implementation, review and hand-off
- read-only critics that look for problems and never edit code

You turn it on in the projects you choose. Your other projects, your global git config and your shell profile stay as they are, and one command removes it again.

MACH is not affiliated with the MACH Alliance (Microservices, API-first, Cloud-native, Headless). Until October 2026 the project was called claude-mini ([ADR-0034](docs/decisions/0034-rename-project-to-mach.md)).

## Requirements

- macOS or Linux
- git, Python 3, jq
- [Claude Code](https://code.claude.com/docs/en/setup), logged in
- [GitHub CLI](https://cli.github.com), logged in: the skills read issues and open pull requests with it
- optional: [Codex CLI](https://github.com/openai/codex) for a second opinion on a diff

`setup/harness assess` tells you which of these are missing.

## Quick start

```bash
git clone https://github.com/Lenivvenil/mach.git ~/mach   # once per machine
cd <your-project>
~/mach/setup/harness assess --project .     # what is there and what is missing; writes nothing
~/mach/setup/harness apply --project .      # adds only what is missing
~/mach/setup/harness verify --project .     # exit 0 means ready
```

Start a new Claude Code session in the project. When Claude tries `git commit -m "just did stuff"`, the hook stops it with this reason:

```text
mach: commit subject is not Conventional Commits. Expected: type(scope?)!?: subject, types feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert|adr. Got: 'just did stuff'
```

To remove everything that `apply` added to the project:

```bash
~/mach/setup/harness uninstall --project .
```

You can also ask Claude itself, "deploy my harness for this project", and give it the path of the clone. The instructions it follows are in [DEPLOY.md](DEPLOY.md).

## What setup changes

There are two layers ([ADR-0031](docs/decisions/0031-project-scoped-plugin-two-layer-deploy.md)).

| Layer | What `apply` does |
|---|---|
| Machine | Checks programs and logins. Installs a program only when you name it with `--allow-system <id>` |
| Project | Enables the plugin with `--scope local` and adds two lines to `.git/info/exclude`, so that local files stay out of commits |

Outside the project only Claude Code's own plugin registry and cache in `~/.claude/plugins/` change. `uninstall` takes the project out of the registry. Claude Code may keep a copy of the plugin in `cache/mach`, which does nothing by itself.

Keep the clone where it is. Projects load the plugin from it.

## What is inside

| Component | What it does |
|---|---|
| `/mach:feature <issue>` | Takes an issue to an open pull request and hands the work over. The owner merges |
| `/mach:plan <issue>` | Writes `plan.md`: options, choice, tests, risks. Can ask the Jev advisory service |
| `/mach:adr-author` | Writes an architecture decision record (MADR 4.0) through an interview |
| `/mach:codex-review [base]` | Asks Codex for a second opinion on the branch or on uncommitted changes |
| `/mach:handoff` | Adds a journal entry and replaces the `STATE.md` snapshot, so that the next session can resume |
| `/mach:domain-discovery` | Runs an Event Storming interview. The `domain-researcher` agent writes the draft |
| `/mach:backlog-review` | Goes through the open issues and runs only the commands you approve |
| `/mach:project-health` | Reports review time, issue age, pending ADRs, and costs from CodeBurn |
| Agents | `adversarial-critic`, `security-reviewer`, `reliability-reviewer`, `docs-reviewer`, `domain-reviewer`, `adr-reviewer`, `backlog-groomer`, `domain-researcher`, `solutions-architect` |
| `PreToolUse` hook | Checks every `git commit` that Claude runs |

Claude picks an agent by its description, and the prompt of an agent is loaded only when it is called. No model is fixed: agents use the model of the session, and Codex reads its own from `~/.codex/config.toml`.

The hook sees only the commits that Claude Code makes. It does not check commits that you make in a terminal.

## Configuration

Defaults are in [`plugin/config/defaults.json`](plugin/config/defaults.json), allowed keys in [`plugin/config/schema.json`](plugin/config/schema.json). A project overrides what it needs in `.claude/mach.json`:

```json
{
  "schema_version": 1,
  "commit": { "types": ["feat", "fix", "docs"] }
}
```

An unknown key is an error, and with a broken config the hook refuses commits instead of falling back to the defaults. Check the file from your project:

```bash
~/mach/plugin/bin/config validate .claude/mach.json
~/mach/plugin/bin/config effective            # defaults merged with the project's values
```

`"output": { "language": "ru" }` switches the setup reports to Russian.

External services are optional. Without Codex, Jev, CodeBurn or a network the harness does less and says what is missing. Jev and CodeBurn are off by default.

## Principles

The full text is in [docs/principles.md](docs/principles.md).

1. **Vagueness is a violation.** Give the right option with a reason, or say "I don't know" and name the experiment.
2. **Claude is a critic, the operator decides.** Only a person closes a trade-off.
3. **Deterministic tooling first, then an agent.**
4. **Knowledge lives in the repository or nowhere.**
5. **Scope is the project boundary.** The harness acts only where the plugin is enabled.
6. **Commands belong to the project.** They are plugin skills with a namespace, not global commands.
7. **An open format is the source of truth, a vendor is replaceable.**
8. **Antifragile by domain, with a 2–3× reserve.**
9. **Takeover is a contract.** When the model fails, the operator goes on from where it stopped.

A rule, a check or a line of a prompt is added only if it names the failure it prevents ([docs/port/PLAN.md §2](docs/port/PLAN.md)).

## Development

The layout, the rules and all checks are in [AGENTS.md](AGENTS.md), which Claude Code reads by itself. The two tests that show the most:

```bash
bash tests/coverage.sh    # all suites, coverage of Python and shell; needs coverage.py, kcov, jq
bash tests/e2e/run.sh     # real Claude Code, stub model, no key; needs claude, jq
```

How version 1 became a plugin is described in [docs/port/PLAN.md](docs/port/PLAN.md). Its retired files are in `docs/history/` in their original wording, partly in Russian, and are listed in `tools/port-run/ledger.tsv`.

`.mcp.json` connects three MCP servers for work on this repository: `serena` and `context7` over stdio, pinned to a version, and `github` over HTTP. The policy is [ADR-0028](docs/decisions/0028-mcp-transport-security.md).

## License

[MIT](LICENSE)
