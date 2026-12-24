param()
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$license = Get-Content -Raw (Join-Path $root 'LICENSE')
if ($license -notmatch 'MIT \+ NO CLAUDE License \(MITNC-1\.0\)' -or
    $license -notmatch 'SPDX-License-Identifier: LicenseRef-MITNC-1\.0') {
  throw 'root LICENSE is not the expected MITNC-1.0 license'
}
foreach ($manifest in @(Get-ChildItem -Recurse -File (Join-Path $root 'packages') -Filter package.json)) {
  $json = Get-Content -Raw $manifest | ConvertFrom-Json
  if ($json.license -ne 'SEE LICENSE IN LICENSE') { throw "package manifest missing MITNC license reference: $($manifest.FullName)" }
  $packageLicense = Join-Path $manifest.DirectoryName 'LICENSE'
  if (-not (Test-Path -LiteralPath $packageLicense)) { throw "package LICENSE missing: $($manifest.DirectoryName)" }
  if ((Get-Content -Raw $packageLicense) -ne $license) { throw "package LICENSE differs from repository LICENSE: $($manifest.DirectoryName)" }
}
$rootManifest = Get-Content -Raw (Join-Path $root 'package.json') | ConvertFrom-Json
if ($rootManifest.license -ne 'SEE LICENSE IN LICENSE') { throw 'root package manifest missing MITNC license reference' }

$checksums = Get-Content (Join-Path $root 'SHA256SUMS') | Where-Object { $_.Trim() } | ForEach-Object {
  $parts = $_ -split '\s+', 2
  [PSCustomObject]@{ Hash = $parts[0]; Path = $parts[1] }
}
foreach ($relative in @('engine/pi2dsh-0.28.0-dshportable.2.tgz', 'engine/dsh-tui-0.21.3-dshportable.1.tgz')) {
  $artifact = Join-Path $root $relative.Replace('/', [IO.Path]::DirectorySeparatorChar)
  $record = $checksums | Where-Object Path -eq $relative | Select-Object -First 1
  if (-not $record) { throw "checksum record missing: $relative" }
  $actual = (Get-FileHash -LiteralPath $artifact -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($actual -ne $record.Hash.ToLowerInvariant()) { throw "artifact checksum mismatch: $relative" }
}

$validator = @'
import fs from 'node:fs'
import path from 'node:path'
import { parseDocument } from 'yaml'

const root = process.argv[1]
const packagesRoot = path.join(root, 'packages')
for (const entry of fs.readdirSync(packagesRoot, { withFileTypes: true }).filter(item => item.isDirectory())) {
  const dir = path.join(packagesRoot, entry.name)
  const manifestPath = path.join(dir, 'package.json')
  const patchPath = path.join(dir, 'cordis.patch.yml')
  JSON.parse(fs.readFileSync(manifestPath, 'utf8'))
  const document = parseDocument(fs.readFileSync(patchPath, 'utf8'))
  if (document.errors.length) throw document.errors[0]
}
JSON.parse(fs.readFileSync(path.join(root, 'package.json'), 'utf8'))
const expectedVersion = '0.3.0-rc.4'
const expectedBudget = { thresholdChars: 8192, headChars: 4096, tailChars: 1024 }
const prunerPackage = '@deepseek-ai/dsh-compaction-tool-result-pruner'
for (const packageName of ['preset', 'acp', 'headless']) {
  const manifest = JSON.parse(fs.readFileSync(path.join(packagesRoot, packageName, 'package.json'), 'utf8'))
  if (manifest.peerDependencies?.[prunerPackage] !== expectedVersion) throw `${packageName} missing tool-result-pruner peer dependency`
  const patch = parseDocument(fs.readFileSync(path.join(packagesRoot, packageName, 'cordis.patch.yml'), 'utf8'))
  if (patch.errors.length) throw patch.errors[0]
  const rows = patch.toJS()
  const insertedRows = rows.flatMap(row => row.insert ?? [])
  let prunerRows = [...rows, ...insertedRows].filter(row => row.id === 'tool-result-pruner')
  if (packageName === 'preset') {
    const preset = insertedRows.find(row => row.id === 'preset-portable')
    const groups = preset?.config?.plugins?.filter(row => row.id === 'compaction') ?? []
    prunerRows = groups.flatMap(group => group.config ?? []).filter(row => row.id === 'tool-result-pruner')
    if (groups.length !== 1 || groups[0].isolate?.toolResultPruner !== true || prunerRows.length !== 1) throw 'preset must mount its pruner in the isolated compaction group'
  } else if (prunerRows.length !== 1 || prunerRows[0].disabled !== false) {
    throw `${packageName} must explicitly enable host-plane pruning`
  }
  for (const [key, expected] of Object.entries(expectedBudget)) {
    if (prunerRows[0].config?.[key] !== expected) throw `${packageName} has invalid ${key}`
  }
}
'@
node --input-type=module -e $validator $root
if ($LASTEXITCODE -ne 0) { throw 'manifest or YAML validation failed' }

$sourceFiles = @(Get-ChildItem -Recurse -Force -File $root | Where-Object {
  $_.FullName -notmatch '[\\/](?:\.git|node_modules)[\\/]'
})
$trackedEnv = & git -C $root ls-files --error-unmatch .env 2>$null
if ($LASTEXITCODE -eq 0 -and $trackedEnv) { throw 'tracked private .env found' }
foreach ($entry in @('skills', 'dist-assets', 'dsh-private-overlay')) {
  $hits = $sourceFiles | Where-Object FullName -Match ([regex]::Escape($entry))
  if ($hits) { throw "private/legacy material found: $entry" }
}

foreach ($profile in @('preset', 'acp', 'headless')) {
  $profilePatch = Get-Content -Raw (Join-Path $root "packages\$profile\cordis.patch.yml")
  if ($profilePatch -match 'complete:\s*true') {
    throw "$profile must not register a complete persona while pi2dsh supplies the child complete prompt"
  }
}

$providerPatch = Get-Content -Raw (Join-Path $root 'packages\providers\cordis.patch.yml')
if ($providerPatch -match 'command-code:') { throw 'Command Code must remain pi2dsh-owned, not a static llm-pi-ai provider' }
foreach ($provider in @('longcat-cn:', 'longcat-global:')) {
  if ($providerPatch -notmatch [regex]::Escape($provider)) { throw "missing public provider: $provider" }
}
if ($providerPatch -notmatch 'displayName: SpaceXSI\s*\r?\n\s*apiKeyEnv: XAI_API_KEY') {
  throw 'SpaceXSI must use XAI_API_KEY instead of OAuth - SuperGrok Subscription log-in is not supported by llm-pi-ai'
}
foreach ($installer in @('install.ps1', 'install.sh')) {
  $text = Get-Content -Raw (Join-Path $root $installer)
  if ($text -notmatch 'pi-mcp-adapter@7\.0\.1') { throw "$installer missing pinned pi-mcp-adapter" }
  if ($text -notmatch '@tintinweb/pi-subagents@0\.20\.0') { throw "$installer missing pi2dsh-compatible pi-subagents pin" }
  if ($text -notmatch 'github:late-in-autumn/pi-commandcode-provider#713a5c292afac362856fcd3c3882daa13c5b6642') { throw "$installer missing pinned GitHub Command Code provider" }
}
$envExample = Get-Content -Raw (Join-Path $root '.env.example')
if ($envExample -notmatch 'MCP_DIRECT_TOOLS=__none__') {
  throw 'proxy-only MCP compatibility flag missing'
}
$corePatch = Get-Content -Raw (Join-Path $root 'packages\core\cordis.patch.yml')
$coreManifest = Get-Content -Raw (Join-Path $root 'packages\core\package.json')
if ($corePatch -notmatch "name: '@late-in-autumn/execute-powershell-dsh'") { throw 'public core missing execute-powershell row' }
if ($coreManifest -notmatch '"@late-in-autumn/execute-powershell-dsh"') { throw 'public core missing execute-powershell dependency' }
foreach ($row in @('mcp-resources')) {
  if ($corePatch -notmatch ("- id: " + [regex]::Escape($row) + "\s*\r?\n\s*disabled: true")) {
    throw "native MCP row not disabled: $row"
  }
}
foreach ($row in @('web-search-deepseek', 'web-deepseek-api')) {
  if ($corePatch -notmatch ("- id: " + [regex]::Escape($row) + "\s*\r?\n\s*disabled: true")) {
    throw "DeepSeek web row not disabled: $row"
  }
}

$acpPatch = Get-Content -Raw (Join-Path $root 'packages\acp\cordis.patch.yml')
if ($acpPatch -match '(?m)^\s*provider:|(?m)^\s*model:' -or $corePatch -match '- id: agent-default-model') {
  throw 'public bundles must leave the default model empty'
}

$webPatch = Get-Content -Raw (Join-Path $root 'packages\web\cordis.patch.yml')
foreach ($row in @('desktop-product-telemetry', 'product-analytics', 'mcp-manager', 'mcp-account', 'ui-settings-web-search')) {
  if ($corePatch -match ("- id: " + [regex]::Escape($row))) { throw "web-only row leaked into core: $row" }
  if ($webPatch -notmatch ("- id: " + [regex]::Escape($row) + "\s*\r?\n\s*disabled: true")) {
    throw "web-only row not disabled in web package: $row"
  }
}

foreach ($patch in @('preset', 'acp', 'headless')) {
  $shellPatch = Get-Content -Raw (Join-Path $root "packages\$patch\cordis.patch.yml")
  if ($shellPatch -notmatch "name: '@deepseek-ai/dsh-tool-bash'") { throw "Unix bash tool missing: $patch" }
  if ($shellPatch -notmatch 'DSH_PORTABLE_PERSISTENT_SHELL') { throw "persistent shell opt-in gate missing: $patch" }
  $manifest = Get-Content -Raw (Join-Path $root "packages\$patch\package.json")
  if ($manifest -notmatch '"@deepseek-ai/dsh-tool-bash"') { throw "Unix bash peer dependency missing: $patch" }
}
Write-Output 'DSH Portable checks passed.'
