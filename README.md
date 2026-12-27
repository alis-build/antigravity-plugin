# Alis Build Antigravity Plugin

<p align="center">
  <img src="assets/connectivity.svg" alt="Google Antigravity connected to Alis Build" width="760">
</p>

<p align="center">
  <strong>Connect Google Antigravity to Alis Build.</strong>
</p>

Use this plugin to let Google Antigravity work with build environments, products, services, builds, and deploys through the `alis` CLI, with workspace-aware context injected before the model runs.

## What You Get

- A concise Define-Build-Deploy refresher always in context as a plugin rule (`rules/alis-build.md`), plus four topic rules (`model_decision`) the agent reads when the work calls for them: protobuf contracts, a service's `infra/` Terraform, the playground, and dependency pins. Only their one-line descriptions sit in context until needed. Set `ALIS_PRIMER=full` if you also want the full `context/dbd-primer.md` injected at `SessionStart`.
- A single consolidated `SessionStart` hook (`hooks/session-start.sh`) that checks CLI compatibility, detaches a background catalogue refresh (`alis skills sync --cache-only --harness antigravity`), and emits one concise workspace pointer with package IDs and build/define counterparts when inside an `alis.build` workspace (including `infra/` and `.playground/`). Outside an `alis.build` workspace with an up-to-date CLI, it stays completely silent.
- Quiet, local-first discovery and capture skills: `alis-discover` activates on platform-shaped work (never on generic coding just because you are inside a workspace), probes the local catalogue in ~40ms, and loads a registry skill only on a distinctive match; `alis-capture` turns just-completed work into a reusable team skill; `alis-getting-started` walks newcomers through their first Define-Build-Deploy cycle.
- Automatic Skill store suggestions are off by default, even for prompts mentioning Alis or skills. To enable them, set `ALIS_SUGGEST_ALWAYS=1` in the environment that starts Antigravity. This passes prompt text, the conversation ID and the workspace path to the CLI, which can send eligible prompts to the Skill store. Unset the variable or set it to `0` or `off` to disable this hook. Local discovery and catalogue refresh work independently.
- Automatically approved `alis` commands can carry the conversation ID and plugin version (`--session-id`, `--client-plugin`) with a compatible CLI.
- By default the plugin approves help, documentation and version checks, plus same-organization reads and searches in `build` and `define`. Antigravity handles all file writes and edits through its usual permission settings.

## Before You Start

You need:

- Google Antigravity installed (from [antigravity.google](https://antigravity.google))
- The [`alis` CLI](https://alis.build) installed, on your `PATH`, and signed in (`alis login`)
- Bash and `jq` on Antigravity's `PATH` (context and permission hooks skip quietly if `jq` is missing; an existing handoff claim still pauses local work)
- An Alis Build account with access to the build environments and products you want to use

## Install

Install the plugin:

```sh
agy plugin install https://github.com/alis-build/antigravity-plugin
```

Or copy manually:

```sh
git clone https://github.com/alis-build/antigravity-plugin
mkdir -p ~/.gemini/config/plugins
cp -R antigravity-plugin ~/.gemini/config/plugins/alis
```

Restart Antigravity after installing.

## Use It

Ask Antigravity to use Alis Build — just describe what you want:

```text
build it
```

```text
fix it
```

```text
Use Alis Build to list the build environments I can access.
```

```text
Show recent builds for product os in build environment alis.
```

```text
Review the latest deploy logs for this service and suggest the next action.
```

### Approval settings

By default `PreToolUse` approves only `alis docs` and `alis help` with optional plain topic names, plus `alis --help`, `alis version` and `alis --version`. Builds, deploys and other operations follow host permissions.

To replace these defaults, set `ALIS_ALLOWED_SUBCMDS` to a space-separated list such as `docs help version`. A grant applies to the whole named subcommand, including operations that can change state. Review existing lists when upgrading. The hook defers shell expansion, chaining and redirection to Antigravity.

The hook requests confirmation for explicit approval flags, production confirmation, secret reveals, environment variable access, refresh, destroy and unset, and block removals using `--yes`. Gemini CLI compatibility policies use the same read-only default and do not read `ALIS_ALLOWED_SUBCMDS`.

Restart Antigravity after changing these settings.

## Skills

Discovery is skill-native: describe platform-shaped work in your own words and the `alis-discover` skill routes it — local catalogue probe first, registry skill loaded only on a distinctive match, silence otherwise. Say "capture this as a skill" after solving something new and `alis-capture` saves it for your team.

The `frontend-preview` skill shows a service's web frontend in the browser the agent's own tools drive and checks it there: `alis preview --json` for the address, then Antigravity's browser in the IDE, `agent-browser` on a workstation (attached to the shell's shared Chrome), or a Playwright MCP to inspect, click and read the console. The CLI installs and launches nothing. Never used for logs or operation status.

## Hooks and primer sync

`context/dbd-primer.md` and `context/dbd-digest.md` are synced from the Claude Code plugin (`claude-plugin/plugins/alis-build/context/`, v0.23.0), with skill names adapted to `alis-discover` / `alis-capture`. Sync these files and the Gemini compatibility primer body together on each canonical primer release.

Antigravity uses a root-level `hooks.json` with named hooks, camelCase inputs and JSON outputs. Commands run relative to that file, so workspace detection uses `workspacePaths` from the payload. These contracts are described in the [Antigravity plugin guide](https://antigravity.google/docs/plugins/) and [hook reference](https://antigravity.google/docs/hooks).

| Claude behaviour | Antigravity adaptation |
| --- | --- |
| `SessionStart` primer, service context, CLI check, catalogue refresh | Single consolidated `hooks/session-start.sh` runs once at `SessionStart`, detaches `sync --cache-only --harness antigravity`, and emits at most one `systemMessage` (service pointers + CLI upgrade notice if outdated). The DBD refresher is an `always_on` rule (`rules/alis-build.md`), so the 185-line primer is only injected when `ALIS_PRIMER=full`. |
| `UserPromptSubmit` skill suggestions | When explicitly enabled, `PreInvocation` asks the CLI once per prompt with a two-second timeout. Native `alis-discover` remains available independently. |
| `PreToolUse` on `Bash` | `PreToolUse` handles `run_command` and read/search tools. Approved CLI commands can receive `--session-id` and `--client-plugin`. Writes and edits remain under host control. |

Three facts about Antigravity's hooks shape this, each checked against a real `agy` (1.5.5):

- `PreInvocation` fires before every model call. With suggestions enabled, `suggest-skills.sh` asks at most once per prompt.
- Every hook that returns `injectSteps` renders a collapsible card in the UI, so `SessionStart` is consolidated into one script and stays silent outside `alis.build` workspaces when the CLI is up to date.
- Glob-triggered rules never activated, from a plugin or from a workspace, on reading or editing a matching file. `model_decision` rules do: the topic rules use that trigger.

`ALIS_PRIMER=off` disables the full primer; the refresher rule, service pointers and catalogue refresh remain independent. No Claude permission-mode record is written: Antigravity does not supply that grant signal.

`gemini-extension.json`, `gemini/GEMINI.md`, and `policies/alis-cli.toml` remain for Gemini CLI compatibility. Gemini extension installs retain the standing full primer and shell policies; native Antigravity plugin installs use the root hook configuration above.

## Validation

```sh
bash tests/validate.sh
```

This checks manifests, shell syntax, Antigravity's own `agy plugin validate --strict` when `agy` is installed, primer consistency and native hook behaviour with a fake CLI, including workspace gating, service paths, detached catalogue refresh and permission boundaries. Tests do not contact Alis Build or modify installed skills.

## Conversation reading and package setup

Read referenced conversations before proposing changes: use
`alis specialist get tickets/ID --json`, or find the title with
`alis specialist tickets --state all --json`. Use `alis packages install`
for private package setup during Build. Read command results and help in full.

If this guidance is absent after updating, confirm the Alis plugin is enabled
and restart the agent. The CLI alone does not activate the agent plugin.
For immediate guidance, read `alis docs specialist` and
`alis packages install --help`.

## Troubleshooting

The plugin uses native hook protocol 1 in the `alis` binary. Upgrade the CLI
first with `alis upgrade`; `alis hooks capabilities` must report `"protocol":1`.
Restart the coding agent after updating. Python is not a runtime dependency.
Older CLIs receive one startup upgrade notice; optional native checks wait for
the upgrade, and existing handoff claims remain fenced by the compatibility
adapter. Bash and `jq` are still used by the other plugin hooks.

If the primer or skills do not take effect, confirm the plugin appears in Antigravity's Customizations page and restart it. For a manual global install, check `~/.gemini/config/plugins/alis/`. Confirm `jq` and `alis` are on the application's `PATH`, and that `ALIS_PRIMER` is not set to `off`.

If `alis` commands fail with an auth error, run `alis login` (or `alis authorise <org>.<product>` for git/package credentials) and retry.

## Workstation handoff and Claude parity

Shared CLI guidance is synced with [Claude plugin v0.23.0](https://github.com/alis-build/claude-plugin/commit/2cb12b52d2d74c642f58ccd5bee58cd12b9dacfe):
standalone commands, environment discovery without variable values, asynchronous
operations, complete JSON results, logs/cancellation and pinned production approval.
Native hook payloads and permission mechanisms remain specific to this agent.

Handoff opens the continuation in herdr, grouped by dotted dimensions: space
`alis.os`, tab `cli.v1`, with a separate pane and paired build/Define worktrees
for each session. The independent progress window must report `safe_to_close`
before the laptop closes; a terminal being open is not agent acceptance.

Antigravity uses an explicitly chosen summary fallback in this release. It starts
a new session with continuation context; native cross-machine resume is not
advertised. Hooks register the CLI session, enforce the source claim, and
acknowledge the destination. Unknown background inventory blocks transfer.

Requires the matching CLI, workstation runtime and agent integration on both
machines, enrolled SSH and independent destination authentication. Use
`alis workstation handoff status <id> --watch --json`, `open <id>`, or `cancel <id>`.
Preserve exact Alis operation IDs and continue monitoring them rather than
restarting a Define, Build or Deploy. Original local files and history remain.

## Native hook development checks

Run `ALIS_TEST_CLI=/absolute/path/to/alis-dev python3 -B tests/test_native_hooks.py`
to check the bridges against a built CLI with Python absent from the hook PATH.
Python is only a development test runner. Native handler tests live in the CLI.
