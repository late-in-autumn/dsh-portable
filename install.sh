#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
install_launchers="${INSTALL_LAUNCHERS:-0}"
command_text="${DSH_COMMAND:-dsh}"
dsh_home="${DSH_HOME:-$HOME/.dsh}"
read -r -a dsh_command <<< "$command_text"

if ((${#dsh_command[@]} == 0)); then
  echo 'DSH_COMMAND must name a command.' >&2
  exit 2
fi

if [[ "${dsh_command[0]}" != */* ]]; then
  resolved_dsh="$(type -P -- "${dsh_command[0]}" || true)"
  if [[ -z "$resolved_dsh" ]]; then
    printf 'DSH_COMMAND executable not found: %s\n' "${dsh_command[0]}" >&2
    exit 2
  fi
  dsh_command[0]="$resolved_dsh"
fi
if ! dsh_command[0]="$(node -e "console.log(require('node:fs').realpathSync(process.argv[1]))" "${dsh_command[0]}")"; then
  printf 'DSH_COMMAND executable not found: %s\n' "${dsh_command[0]}" >&2
  exit 2
fi
if [[ "${dsh_command[0]}" == "$HOME/.local/bin/dsh" ]]; then
  echo 'DSH_COMMAND resolves to the generated dsh launcher; set DSH_COMMAND to the original absolute dsh path.' >&2
  exit 2
fi

if [[ -n "${DSH_PORTABLE_ENGINE_SPEC:-}" ]]; then
  engine_spec="$DSH_PORTABLE_ENGINE_SPEC"
else
  engine_spec="$root/engine/pi2dsh-0.28.0-dshportable.2.tgz"
fi
tui_spec="$root/engine/dsh-tui-0.21.3-dshportable.1.tgz"
[[ -f "$engine_spec" ]] || { echo "Missing pi2dsh engine spec: $engine_spec" >&2; exit 2; }
[[ -f "$tui_spec" ]] || { echo "Missing dsh-TUI spec: $tui_spec" >&2; exit 2; }
for artifact in "$engine_spec" "$tui_spec"; do
  relative="${artifact#"$root/"}"
  expected="$(awk -v path="$relative" '$2 == path { print $1 }' "$root/SHA256SUMS")"
  if [[ -z "$expected" ]]; then
    echo "No checksum recorded for bundled artifact: $relative" >&2
    exit 2
  fi
  actual="$(node -e "const f=require('node:fs'),c=require('node:crypto'); console.log(c.createHash('sha256').update(f.readFileSync(process.argv[1])).digest('hex'))" "$artifact")"
  if [[ "$actual" != "$expected" ]]; then
    echo "Bundled artifact checksum verification failed: $relative" >&2
    exit 2
  fi
done

quote_array() {
  printf -v quoted '%q ' "$@"
  printf '%s' "${quoted% }"
}

profile_has_dependency() {
  local profile="$1" package="$2" manifest="$dsh_home/profiles/$profile/package.json"
  [[ -f "$manifest" ]] && node -e "const p=require(process.argv[1]); process.exit(Object.hasOwn(p.dependencies??{},process.argv[2])?0:1)" "$manifest" "$package"
}

remove_legacy_bundles() {
  local profile="$1" package
  for package in '@local/dsh-common' '@local/dsh-preset' '@local/dsh-acp-roster' '@local/dsh-headless-roster'; do
    if profile_has_dependency "$profile" "$package"; then
      "${dsh_command[@]}" plugin --profile "$profile" remove "$package"
    fi
  done
}

install_launcher() {
  local name="$1"
  shift
  local destination="$HOME/.local/bin/$name"
  local command_line fixed_args=""
  command_line="$(quote_array "${dsh_command[@]}")"
  if (($# > 0)); then fixed_args=" $(quote_array "$@")"; fi
  cat > "$destination" <<EOF
#!/usr/bin/env bash
set -euo pipefail

portable_env_file=$(printf '%q' "$root/.env")
if [[ -f "\$portable_env_file" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "\$portable_env_file"
  set +a
fi
export MCP_DIRECT_TOOLS="\${MCP_DIRECT_TOOLS:-__none__}"
${LAUNCHER_SETUP:-}exec $command_line$fixed_args "\$@"
EOF
  chmod 700 "$destination"
}

for profile in tui web acp headless; do
  remove_legacy_bundles "$profile"
done

"${dsh_command[@]}" plugin --profile tui add "$tui_spec"
"${dsh_command[@]}" plugin --profile tui add "file:$root/packages/core" "file:$root/packages/providers" "file:$root/packages/preset"
"${dsh_command[@]}" plugin --profile web add "file:$root/packages/core" "file:$root/packages/providers" "file:$root/packages/preset" "file:$root/packages/web"
"${dsh_command[@]}" plugin --profile acp add "file:$root/packages/core" "file:$root/packages/providers" "file:$root/packages/acp"
"${dsh_command[@]}" plugin --profile headless add "file:$root/packages/core" "file:$root/packages/providers" "file:$root/packages/headless"

for profile in tui web acp headless; do
  "${dsh_command[@]}" plugin --profile "$profile" add "$engine_spec"
  "${dsh_command[@]}" plugin --profile "$profile" add 'github:late-in-autumn/pi-commandcode-provider#713a5c292afac362856fcd3c3882daa13c5b6642'
  "${dsh_command[@]}" plugin --profile "$profile" add '@tintinweb/pi-subagents@0.20.0'
  "${dsh_command[@]}" plugin --profile "$profile" add 'pi-mcp-adapter@7.0.1'
done

if [[ "$install_launchers" == "1" ]]; then
  mkdir -p "$HOME/.local/bin"
  install_launcher dsh
  install_launcher dsh-web --profile web --no-open --port 0
  LAUNCHER_SETUP=$'export DSH_TUI_PRESET="${DSH_TUI_PRESET:-portable}"\n' install_launcher dsh-tui --profile tui
  install_launcher dsh-headless --profile headless
  install_launcher dsh-acp --profile acp
fi

printf '%s\n' 'Installed public DSH Portable Pi compatibility layer.'
if [[ "$install_launchers" == "1" ]]; then
  printf '%s\n' 'Installed launchers under ~/.local/bin.'
fi
