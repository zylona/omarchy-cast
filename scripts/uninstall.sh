#!/usr/bin/env bash
set -euo pipefail

plugin_id="io.github.zylona.omarchy-cast"
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app_dir="${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-cast"
cli_link="${HOME}/.local/bin/omarchy-cast"

omarchy-cast stop --quiet 2>/dev/null || true
if command -v omarchy >/dev/null 2>&1; then
  export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
  omarchy plugin disable "$plugin_id" 2>/dev/null || true
fi

if [[ -L "$cli_link" && "$(readlink "$cli_link")" == "$app_dir/scripts/omarchy-cast" ]]; then
  unlink "$cli_link"
fi
if [[ -L "$app_dir" && "$(realpath -m "$app_dir")" == "$(realpath -m "$project_dir")" ]]; then
  unlink "$app_dir"
fi
if command -v omarchy >/dev/null 2>&1; then
  omarchy shell shell reloadPlugins 2>/dev/null || true
fi

printf 'Omarchy Cast CLI integration removed. User settings and logs were kept.\n'
printf 'To remove the plugin checkout, run: omarchy plugin remove %s\n' "$plugin_id"
