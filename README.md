# DSH Portable

[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](LICENSE)

**A vendor-agnostic (portable) DeepSeek Harness distribution with built-in Pi compatibility.**

DSH Portable turns stock DSH into a neutral agent host: the DeepSeek-account and
DeepSeek-LLM bindings are switched off, a common set of model providers is wired into
`llm-pi-ai`, and a pinned `pi2dsh` engine lets unmodified Pi packages run as native
DSH plugins — web, TUI, ACP, and headless.

It ships no MCP servers, no skill bodies, and no machine-local configuration. Those
belong in a separate private overlay (see [Private material](#private-material)).

## What you get out of the box

| Area | Behavior |
|---|---|
| Vendor-agnostic core | DeepSeek LLM/account rows, telemetry, native MCP, and DeepSeek-backed web search are disabled; routing goes through `llm-pi-ai` and Pi MCP |
| Subscription providers | GitHub Copilot, OpenAI Codex, and Kimi for Coding via pi2dsh OAuth (`/login`) |
| API-key providers | Hugging Face, LongCat CN / Global, Mistral, OpenCode Zen / Go, OpenRouter, SpaceXSI (xAI) via credential references |
| Pi compatibility | The bundled pi2dsh engine mounts Pi packages from npm as native DSH plugins |
| MCP adapter | pi-mcp-adapter@7.0.1 is installed in every profile; server definitions remain user/private configuration |
| PowerShell | `@late-in-autumn/execute-powershell-dsh` is the public Windows PowerShell tool and replaces built-in `pwsh` when active |
| Command Code | the GitHub fork `late-in-autumn/pi-commandcode-provider` with session affinity support and a live, multi-protocol model catalog served through pi2dsh |
| Portable preset | A `portable` agent preset for web/TUI with persona, compaction, terminals, the platform shell tool, and the file-tools toggle; persistent shell tools are opt-in |
| Tool-output pruning | Enabled on every surface: preset-owned for web/TUI and host-owned for ACP/headless; runs when compaction detects pressure or overflow |
| Surfaces | `web`, `tui`, `acp`, and `headless` profile bundles |

## Compatibility

| Component | Pinned to |
|---|---|
| DSH host | `0.3.0-rc.4` peer range |
| Node.js | `>= 24.9.0` |
| Compatibility engine | bundled artifact in `engine/` (see below) |
| Command Code provider | GitHub `late-in-autumn/pi-commandcode-provider` at `713a5c292afac362856fcd3c3882daa13c5b6642` |
| MCP adapter | pi-mcp-adapter@7.0.1 |

The installer verifies the bundled engine checksum; only the matrix above is tested.
Combining these bundles with a different DSH release train is unsupported.

## Packages

| Package | Purpose |
|---|---|
| `packages/core` | Vendor-agnostic baseline: disables DeepSeek-specific rows and common native web tooling; owns the public Windows PowerShell plugin |
| `packages/providers` | Provider route references for Copilot, Codex, Kimi, Hugging Face, LongCat, Mistral, OpenCode, OpenRouter, SpaceXSI (xAI) |
| `packages/preset` | `portable` agent preset for web/TUI, including `file-tools.js` |
| `packages/web` | Web-only native MCP/settings overrides |
| `packages/acp` | ACP surface roster |
| `packages/headless` | Headless surface roster |

## Install

Unix:

```sh
./install.sh
# Optional generated launchers in ~/.local/bin:
INSTALL_LAUNCHERS=1 ./install.sh
```

Windows (PowerShell 7):

```powershell
pwsh -NoProfile -File .\install.ps1
# Optional .cmd launchers under %LOCALAPPDATA%\dsh-portable\bin:
pwsh -NoProfile -File .\install.ps1 -InstallLaunchers
```

The installer:

1. Verifies the bundled engine checksum (`SHA256SUMS`).
2. Removes known bundles from the previous `@local/dsh-*` layout when they are installed.
3. Installs the public packages into `tui`, `web`, `acp`, and `headless`.
4. Installs the bundled pi2dsh engine, the GitHub-pinned Command Code provider at `713a5c292afac362856fcd3c3882daa13c5b6642`, `@tintinweb/pi-subagents@0.20.0`, and `pi-mcp-adapter@7.0.1` into every profile.
5. Disables DSH's built-in subagent plugins so pi-subagents is the sole subagent implementation.
6. Provides `execute_powershell` on Windows from the public `core` package.

It installs the MCP **adapter**, but not MCP server definitions, skills, private tools, or credentials. Optional launchers load a repository `.env` file and preserve `MCP_DIRECT_TOOLS=__none__`. Server-specific variables, including Brave credentials, belong in the private overlay.


## MCP adapter compatibility

DSH Portable installs `pi-mcp-adapter@7.0.1` as a Pi package so it is available on every supported surface. The public distribution intentionally does not choose servers or ship credentials. Put reusable server definitions in the adapter's standard global file:

```text
~/.config/mcp/mcp.json
```

A project can additionally provide `.mcp.json`. The adapter merges its standard sources and starts servers lazily; private executables, API-key files, and server-specific environment should stay in the private overlay.

This pinned pi2dsh fork cannot express Pi's `registerTool.activation` contract used for deferred/search-mode MCP tools. Generated launchers therefore set:

```text
MCP_DIRECT_TOOLS=__none__
```

That keeps the single mcp proxy tool and disables unsupported deferred-tool registration. Generated launchers on both platforms set it automatically. If you use a custom launcher, preserve the value in that launcher's environment. Calling the migrated MCP servers directly still works; Brave Search, You Search, and open-websearch were validated during development. Direct/search-exposure settings are not supported until pi2dsh gains activation support.

## Persistent shells and permission modes

The one-shot platform shell tool remains available: `bash` on Unix and
`execute_powershell` on Windows. Persistent Bash/PowerShell agent tools are disabled
by default. A live persistent process captures its shell environment and permission
context, which can prevent a thread from moving cleanly between DSH permission modes.
The terminal service remains mounted; this change removes only the stateful tool wrapper.

Opt in only when stateful shell reuse is required and changing permission modes is not:

```sh
export DSH_PORTABLE_PERSISTENT_SHELL=1
```

Leaving the variable unset, empty, or at any other value keeps both
`persistent-bash` and `persistent-pwsh` disabled. The Windows/Unix platform gate
still selects the supported backend.
## Launch

```sh
# Web
MCP_DIRECT_TOOLS=__none__ "${DSH_COMMAND:-dsh}" --profile web --port 0

# TUI with the Portable preset
MCP_DIRECT_TOOLS=__none__ DSH_TUI_PRESET=portable "${DSH_COMMAND:-dsh}" --profile tui

# ACP / headless
MCP_DIRECT_TOOLS=__none__ "${DSH_COMMAND:-dsh}" --profile acp
MCP_DIRECT_TOOLS=__none__ "${DSH_COMMAND:-dsh}" --profile headless "task"
```

## Authentication

OAuth providers are authenticated through pi2dsh and referenced by the provider
rows, so no token ever lands in a config file:

```text
/login github-copilot
/login openai-codex
/login kimi-coding
```

The rows reference `PI2DSH_OAUTH_GITHUB_COPILOT`, `PI2DSH_OAUTH_OPENAI_CODEX`, and
`PI2DSH_OAUTH_KIMI_CODING` respectively; pi2dsh publishes and refreshes the tokens
into the DSH credential store automatically.

API-key providers read credential references only — set them in the environment or
store them through DSH's credentials service. SpaceXSI intentionally uses `XAI_API_KEY`
on the API route because the pi2dsh project does not implement the xAI OAuth flow. Under
The X Subscription, API keys and OAuth draw from the same quota pool:

```sh
export HF_TOKEN=...
export MISTRAL_API_KEY=...
export OPENCODE_API_KEY=...
export OPENROUTER_API_KEY=...
export LONGCAT_CN_API_KEY=...
export LONGCAT_GLOBAL_API_KEY=...
export XAI_API_KEY=...
```

### Command Code

The Command Code GitHub fork is installed as a Pi package and its model list is fetched live from the
Command Code API at startup; pi2dsh owns the route, transport selection per model,
and requests. It is deliberately **not** duplicated as a static `llm-pi-ai` provider,
because that catalog is dynamic and spans several wire protocols.

Authenticate with the Pi flow or an environment variable:

```text
/login command-code
# or
export CMD_API_KEY=...        # COMMAND_CODE_API_KEY also works
```

Known limitation: DSH's Models page cannot currently render an API-key editor for
Command Code, because pi2dsh-registered Pi providers have no static pi-ai catalog
entry for `llm-pi-ai` to attach to. Use `/login command-code` or the environment
variables above.

## The pinned compatibility engine

The Pi bridge is a **tested, currently unupstreamed pi2dsh fork**, bundled as
`engine/pi2dsh-0.28.0-dshportable.2.tgz`.

- The artifact filename is renamed so the distribution does not claim to be the
  upstream `pi2dsh@0.28.0-next.1` release; the package metadata inside the tarball is
  the tested build.
- `engine/provenance.json`, `SHA256SUMS`, `THIRD_PARTY_NOTICES.md`, `engine/LICENSE`,
  and `engine/PI-LICENSE` record origin, checksum, target DSH/Node versions, and
  upstream MIT notices (pi2dsh and vendored Pi).
- Do **not** publish this artifact under the upstream `pi2dsh` name. If npm
  publication is needed, repack it under your own scope/name and keep the notices.
- When the fork changes, regenerate the artifact from a reproducible build and update
  the checksum and provenance together.

### Dogfooding another build (development only)

```sh
DSH_PORTABLE_ENGINE_SPEC=/absolute/path/to/pi2dsh.tgz ./install.sh
```

```powershell
pwsh -NoProfile -File .\install.ps1 -EngineSpec C:\path\to\pi2dsh.tgz
```

An override bypasses the bundled checksum contract and is not a supported release
combination.

## Private material

Keep the following in a separate private repository, installed **after** the public
packages:

- MCP server definitions and their executables/keys (the adapter itself is public and installed here)
- skill bodies and private skill directories
- private provider defaults and review agents
- host-specific tools and overlays

Do not add private skill paths, machine-local executable paths, or local `file:`
dependencies to this repository.

## Development checks

```powershell
pnpm install --ignore-scripts
pwsh -NoProfile -File .\scripts\check.ps1
```

The check is a recurring regression gate, not an installer or a substitute for boot
validation: it verifies the engine checksum, parses every package patch and manifest,
rejects a tracked `.env` and legacy/private path names, and checks the public provider,
PowerShell, MCP, launcher, and web-only contracts. It is a static validation layer,
not a substitute for booting the profiles and testing their runtime composition.

## License

The original DSH Portable distribution work (installers, profile packages,
configuration patches, scripts, and project documentation) is source-available
under [`MITNC-1.0`](LICENSE), SPDX identifier `LicenseRef-MITNC-1.0`.

That scope does not replace or override third-party licenses. Bundled pi2dsh and
vendored Pi sources remain MIT-licensed (`engine/LICENSE` and `engine/PI-LICENSE`),
and the bundled DSH TUI remains MIT-licensed as recorded inside its tarball.
Installed npm components retain their own licenses: Command Code is Apache-2.0;
pi-subagents, pi-mcp-adapter, and execute-powershell-dsh are MIT.

See [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) for the complete scope,
component inventory, notices, and provenance requirements.
