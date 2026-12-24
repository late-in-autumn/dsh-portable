# DSH Portable provenance and third-party notices

## License scope

The original DSH Portable distribution work — its installers, profile packages,
patches, scripts, and project documentation — is licensed under the repository-root
`LICENSE` (`MITNC-1.0`, with SPDX identifier `LicenseRef-MITNC-1.0`). This is a
source-available MIT-derived license, not an OSI Open Source or FSF Free Software
license. Each first-party package directory also contains a copy of the root
license so npm packages that say `SEE LICENSE IN LICENSE` remain self-contained.

That license applies only to material for which this repository's author holds
copyright or has authority to license it. It does **not** replace, override, or
revoke any third-party license. Bundled artifacts, downloaded packages, upstream
source, forks, and vendored code retain their original licenses and notices.

## Bundled artifacts and host dependencies

### pi2dsh compatibility engine

`engine/pi2dsh-0.28.0-dshportable.2.tgz` is an unupstreamed distribution fork
based on pi2dsh `0.28.0-next.1` by `weijiafu14` and contributors. The artifact
contains upstream code and vendored Pi sources. The upstream pi2dsh license and
Pi notice remain in the repository as `engine/LICENSE` and `engine/PI-LICENSE`,
and the tarball includes its `package/LICENSE` file. These components remain
under their original MIT licenses.

The original DSH Portable packaging and compatibility configuration around this
artifact do not alter that upstream MIT grant. Before publication, preserve the
engine source diff or source archive, the upstream base revision, generated
`LICENSE`/`PI-LICENSE` files, checksum, and provenance records.

### DSH TUI

`engine/dsh-tui-0.21.3-dshportable.1.tgz` is a compatibility build based on
`@deepseek-harness-tui/dsh-tui` 0.21.3 by chimney. It remains MIT-licensed, with
its `package/LICENSE` notice retained inside the tarball. See
`engine/dsh-tui-provenance.json` and `SHA256SUMS` for origin and integrity data.

### DSH host packages referenced by the profile bundles

The following `0.3.0-rc.4` components are supplied by DeepSeek Harness itself and
are referenced as peer packages or named Cordis rows. They remain MIT-licensed;
DSH Portable does not claim ownership of them:

- `@deepseek-ai/dsh-agent-instructions`
- `@deepseek-ai/dsh-agent-preset`
- `@deepseek-ai/dsh-command-compact`
- `@deepseek-ai/dsh-compaction-basic`
- `@deepseek-ai/dsh-llm-deepseek`
- `@deepseek-ai/dsh-llm-deepseek-account`
- `@deepseek-ai/dsh-llm-pi-ai`
- `@deepseek-ai/dsh-persona`
- `@deepseek-ai/dsh-terminal`
- `@deepseek-ai/dsh-terminal-bash`
- `@deepseek-ai/dsh-time-context`
- `@deepseek-ai/dsh-tool-bash`
- `@deepseek-ai/dsh-tool-bash-persistent`
- `@deepseek-ai/dsh-tool-pwsh-persistent`
- `@deepseek-ai/dsh-tools`

## Installed npm components

The public installer installs or invokes these third-party components:

| Component | Version/range | Upstream license | Role |
|---|---:|---|---|
| `late-in-autumn/pi-commandcode-provider` (GitHub) | `713a5c292afac362856fcd3c3882daa13c5b6642` | Apache-2.0 | Forked Pi provider installed into every profile; enables session affinity headers |
| `@tintinweb/pi-subagents` | 0.20.0 | MIT | Pi subagent implementation installed into every profile |
| `pi-mcp-adapter` | 7.0.1 | MIT | Pi MCP adapter installed into every profile |
| `@late-in-autumn/execute-powershell-dsh` | ^1.2.0 | MIT | Public Windows PowerShell command/tool |
| `yaml` | ^2.9.0 | ISC | Development-only manifest/patch validation |

Their notices are supplied by their npm packages. Additional dependencies are
governed by the licenses included in those packages and their dependency trees.
The generated launcher commands, install commands, and Cordis configuration in
this repository are original DSH Portable material under the root MITNC license;
that does not change the licenses of the programs those commands invoke.

## Provenance records

- `engine/provenance.json` records the pi2dsh base, fork status, target runtime,
  and artifact hash.
- `engine/dsh-tui-provenance.json` records the DSH TUI base and compatibility
  build.
- `SHA256SUMS` verifies the exact bundled artifacts.

Do not remove or rewrite upstream notices when repackaging. Keep this file and the
root `LICENSE` together with redistributed DSH Portable source or artifacts.
