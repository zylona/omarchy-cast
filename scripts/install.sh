#!/usr/bin/env bash
set -euo pipefail

plugin_id="io.github.zylona.omarchy-cast"
project_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
app_dir="${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-cast"
plugin_dir="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/${plugin_id}"
bin_dir="${HOME}/.local/bin"
cli_link="${bin_dir}/omarchy-cast"

for required in manifest.json BarWidget.qml Settings.qml i18n scripts/omarchy-cast web/index.html; do
  if [[ ! -e "${project_dir}/${required}" ]]; then
    printf 'Missing project file: %s\n' "${project_dir}/${required}" >&2
    exit 1
  fi
done

mkdir -p "$(dirname "$app_dir")" "$(dirname "$plugin_dir")" "$bin_dir"
if [[ -e "$app_dir" && ! -L "$app_dir" ]]; then
  printf 'Refusing to replace non-symlink application path: %s\n' "$app_dir" >&2
  exit 1
fi
ln -sfn "$project_dir" "$app_dir"

if [[ -e "$cli_link" && ! -L "$cli_link" ]]; then
  printf 'Refusing to replace non-symlink command: %s\n' "$cli_link" >&2
  exit 1
fi
if [[ -L "$cli_link" && "$(readlink "$cli_link")" != "$app_dir/scripts/omarchy-cast" ]]; then
  printf 'Refusing to replace a command link owned by another installation: %s\n' "$cli_link" >&2
  exit 1
fi
ln -sfn "$app_dir/scripts/omarchy-cast" "$cli_link"

# When installed through `omarchy plugin add`, the checkout is already the
# plugin directory. For a separate development checkout, copy only plugin
# entry files and translations; leave unrelated files and user data untouched.
if [[ "$(realpath -m "$project_dir")" != "$(realpath -m "$plugin_dir")" ]]; then
  if [[ -f "${plugin_dir}/manifest.json" ]] && ! grep -Fq '"id": "'"${plugin_id}"'"' "${plugin_dir}/manifest.json"; then
    printf 'Refusing to overwrite a different plugin at: %s\n' "$plugin_dir" >&2
    exit 1
  fi
  mkdir -p "${plugin_dir}/i18n"
  install -m 0644 "${project_dir}/manifest.json" "${plugin_dir}/manifest.json"
  install -m 0644 "${project_dir}/BarWidget.qml" "${plugin_dir}/BarWidget.qml"
  install -m 0644 "${project_dir}/Settings.qml" "${plugin_dir}/Settings.qml"
  install -m 0644 "${project_dir}/i18n/"*.json "${plugin_dir}/i18n/"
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

printf 'Installed Omarchy Cast. Ensure %s is in PATH, then open Cast on the bar.\n' "$bin_dir"
