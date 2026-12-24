[CmdletBinding()]
param(
  [string]$DshCommand = $(if ($env:DSH_COMMAND) { $env:DSH_COMMAND } else { 'dsh' }),
  [string]$EngineSpec = $env:DSH_PORTABLE_ENGINE_SPEC,
  [switch]$InstallLaunchers
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$envFile = Join-Path $root '.env'
$dshHome = if ($env:DSH_HOME) { $env:DSH_HOME } else { Join-Path $HOME '.dsh' }
$localAppData = if ($env:LOCALAPPDATA) { $env:LOCALAPPDATA } else { Join-Path $HOME 'AppData\Local' }
$binDir = Join-Path $localAppData 'dsh-portable\bin'

function Split-CommandLine([string]$text) {
  $errors = $null
  $tokens = [System.Management.Automation.PSParser]::Tokenize($text, [ref]$errors)
  if ($errors.Count) { throw "Cannot parse DSH_COMMAND: $($errors[0].Message)" }
  @($tokens | Where-Object Type -notin @('NewLine', 'StatementSeparator', 'EndOfInput') | ForEach-Object Content)
}

function Quote-CmdArgument([string]$text) {
  if ($text -notmatch '[\s&|<>^()%!]') { return $text }
  '"' + $text.Replace('"', '""') + '"'
}

$command = @(Split-CommandLine $DshCommand)
if ($command.Count -eq 0) { throw 'DSH_COMMAND must name a command.' }
if ($command[0] -notmatch '[\\/]') {
  $command[0] = (Get-Command $command[0] -CommandType Application -ErrorAction Stop).Source
}
if ($command[0] -and [IO.Path]::GetFullPath($command[0]) -eq [IO.Path]::GetFullPath((Join-Path $binDir 'dsh.cmd'))) {
  throw 'DSH_COMMAND resolves to the generated dsh launcher; pass -DshCommand with the original absolute dsh path.'
}

function Invoke-Dsh([Parameter(ValueFromRemainingArguments = $true)][string[]]$Arguments) {
  $prefix = if ($command.Count -gt 1) { @($command[1..($command.Count - 1)]) } else { @() }
  & $command[0] @prefix @Arguments
  if ($LASTEXITCODE -ne 0) { throw "dsh exited with code $LASTEXITCODE" }
}

function Remove-LegacyBundles([string]$profile) {
  $manifestPath = Join-Path $dshHome "profiles\$profile\package.json"
  if (-not (Test-Path -LiteralPath $manifestPath)) { return }
  $manifest = Get-Content -Raw -LiteralPath $manifestPath | ConvertFrom-Json
  foreach ($package in @('@local/dsh-common', '@local/dsh-preset', '@local/dsh-acp-roster', '@local/dsh-headless-roster')) {
    if ($manifest.dependencies -and $manifest.dependencies.PSObject.Properties.Name -contains $package) {
      Invoke-Dsh plugin --profile $profile remove $package
    }
  }
}

function Write-Launcher([string]$name, [string]$profile, [string]$extraArgs = '') {
  New-Item -ItemType Directory -Force -Path $binDir | Out-Null
  $joined = ($command | ForEach-Object { Quote-CmdArgument $_ }) -join ' '
  $profileArgs = if ($profile) { " --profile $profile" } else { '' }
  $preset = if ($name -eq 'dsh-tui') { "if not defined DSH_TUI_PRESET set `"DSH_TUI_PRESET=portable`"`r`n" } else { '' }
  $mcpMode = "if not defined MCP_DIRECT_TOOLS set `"MCP_DIRECT_TOOLS=__none__`"`r`n"
  $loadEnv = "if exist `"$envFile`" for /f `"usebackq eol=# tokens=1,* delims==`" %%A in (`"$envFile`") do if not `"%%A`"==`"`" set `"%%A=%%B`"`r`n"
  $content = "@echo off`r`nsetlocal`r`n$loadEnv$preset$mcpMode$joined$profileArgs$extraArgs %*`r`nexit /b %ERRORLEVEL%`r`n"
  [IO.File]::WriteAllText((Join-Path $binDir "$name.cmd"), $content, [Text.UTF8Encoding]::new($false))
}

if (-not $EngineSpec) {
  $EngineSpec = Join-Path $root 'engine\pi2dsh-0.28.0-dshportable.2.tgz'
}
$TuiSpec = Join-Path $root 'engine\dsh-tui-0.21.3-dshportable.1.tgz'
if (-not (Test-Path -LiteralPath $EngineSpec)) { throw "Missing pi2dsh engine spec: $EngineSpec" }
if (-not (Test-Path -LiteralPath $TuiSpec)) { throw "Missing dsh-TUI spec: $TuiSpec" }
$checksums = Get-Content (Join-Path $root 'SHA256SUMS') | Where-Object { $_.Trim() } | ForEach-Object {
  $parts = $_ -split '\s+', 2
  [PSCustomObject]@{ Hash = $parts[0]; Path = $parts[1] }
}
foreach ($artifact in @($EngineSpec, $TuiSpec)) {
  $relative = [IO.Path]::GetRelativePath($root, $artifact).Replace('\', '/')
  $record = $checksums | Where-Object Path -eq $relative | Select-Object -First 1
  if (-not $record) { throw "No checksum recorded for bundled artifact: $relative" }
  $actual = (Get-FileHash -LiteralPath $artifact -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($actual -ne $record.Hash.ToLowerInvariant()) { throw "Bundled artifact checksum verification failed: $relative" }
}

foreach ($profile in @('tui', 'web', 'acp', 'headless')) {
  Remove-LegacyBundles $profile
}

Invoke-Dsh plugin --profile tui add $TuiSpec
Invoke-Dsh plugin --profile tui add "file:$root\packages\core" "file:$root\packages\providers" "file:$root\packages\preset"
Invoke-Dsh plugin --profile web add "file:$root\packages\core" "file:$root\packages\providers" "file:$root\packages\preset" "file:$root\packages\web"
Invoke-Dsh plugin --profile acp add "file:$root\packages\core" "file:$root\packages\providers" "file:$root\packages\acp"
Invoke-Dsh plugin --profile headless add "file:$root\packages\core" "file:$root\packages\providers" "file:$root\packages\headless"
foreach ($profile in @('tui', 'web', 'acp', 'headless')) {
  Invoke-Dsh plugin --profile $profile add $EngineSpec
  Invoke-Dsh plugin --profile $profile add 'github:late-in-autumn/pi-commandcode-provider#713a5c292afac362856fcd3c3882daa13c5b6642'
  Invoke-Dsh plugin --profile $profile add '@tintinweb/pi-subagents@0.20.0'
  Invoke-Dsh plugin --profile $profile add 'pi-mcp-adapter@7.0.1'
}

if ($InstallLaunchers) {
  Write-Launcher 'dsh' ''
  Write-Launcher 'dsh-web' 'web' ' --no-open --port 0'
  Write-Launcher 'dsh-tui' 'tui'
  Write-Launcher 'dsh-acp' 'acp'
  Write-Launcher 'dsh-headless' 'headless'
}

Write-Output 'Installed public DSH Portable Pi compatibility layer.'
if ($InstallLaunchers) {
  Write-Output "Installed launchers under $binDir."
  Write-Output "Add this directory to your user PATH: $binDir"
}
