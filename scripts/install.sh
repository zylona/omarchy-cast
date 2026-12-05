#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app_dir="${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-cast"
plugin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/local.omarchy-cast"
bin_dir="${HOME}/.local/bin"

mkdir -p "$(dirname "$app_dir")" "$(dirname "$plugin_dir")" "$bin_dir"
ln -sfn "$project_dir" "$app_dir"
ln -sfn "$app_dir/scripts/omarchy-cast" "$bin_dir/omarchy-cast"
rm -rf "$plugin_dir"
cp -a "$app_dir/plugin" "$plugin_dir"

if command -v omarchy >/dev/null 2>&1; then
  export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
  omarchy bar put local.omarchy-cast --section right
  omarchy shell shell reloadPlugins || true
fi

printf 'Installed Omarchy Cast. Ensure %s is in PATH, then open the Cast widget on the bar.\n' "$bin_dir"
