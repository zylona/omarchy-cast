#!/usr/bin/env bash
set -euo pipefail

plugin_id="io.github.zylona.omarchy-cast"
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
plugin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/${plugin_id}"

for required in manifest.json BarWidget.qml Settings.qml i18n scripts/omarchy-cast web/index.html; do
  if [[ ! -e "${project_dir}/${required}" ]]; then
    printf 'Missing project file: %s\n' "${project_dir}/${required}" >&2
    exit 1
  fi
done

mkdir -p "$(dirname "$plugin_dir")"
if [[ -e "$plugin_dir" || -L "$plugin_dir" ]]; then
  if [[ "$(realpath -m "$project_dir")" != "$(realpath -m "$plugin_dir")" ]]; then
    printf 'Refusing to replace an existing plugin installation: %s\n' "$plugin_dir" >&2
    printf 'Use `omarchy plugin add %s` to install or update the marketplace copy.\n' "https://github.com/zylona/omarchy-cast.git" >&2
    exit 1
  fi
else
  ln -s "$project_dir" "$plugin_dir"
fi

if command -v omarchy >/dev/null 2>&1; then
  export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
  if command -v omarchy-shell >/dev/null 2>&1; then
    omarchy-shell shell rescanPlugins
  fi
  omarchy plugin validate "$plugin_dir"
  omarchy plugin enable "$plugin_id" --section right
  omarchy shell shell reloadPlugins || true
fi

printf 'Installed Omarchy Cast from this checkout. The plugin runs its CLI directly; no PATH setup is needed.\n'
