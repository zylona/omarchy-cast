#!/usr/bin/env bash
set -euo pipefail

plugin_id="io.github.zylona.omarchy-cast"
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
plugin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/${plugin_id}"

"${project_dir}/scripts/omarchy-cast" stop --quiet 2>/dev/null || true
if command -v omarchy >/dev/null 2>&1; then
  export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
  omarchy plugin disable "$plugin_id" 2>/dev/null || true
fi

if [[ -L "$plugin_dir" && "$(realpath -m "$plugin_dir")" == "$(realpath -m "$project_dir")" ]]; then
  unlink "$plugin_dir"
fi
if command -v omarchy >/dev/null 2>&1; then
  omarchy shell shell reloadPlugins 2>/dev/null || true
fi

printf 'Omarchy Cast local checkout integration removed. User settings and logs were kept.\n'
printf 'For a marketplace installation, remove it with: omarchy plugin remove %s\n' "$plugin_id"
