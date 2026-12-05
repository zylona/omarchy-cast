#!/usr/bin/env bash
set -euo pipefail

omarchy-cast stop --quiet 2>/dev/null || true
omarchy plugin disable local.omarchy-cast 2>/dev/null || true
rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/omarchy/plugins/local.omarchy-cast"
rm -f "$HOME/.local/bin/omarchy-cast"
rm -f "${XDG_DATA_HOME:-$HOME/.local/share}/omarchy-cast"
omarchy shell shell reloadPlugins 2>/dev/null || true
