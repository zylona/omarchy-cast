#!/usr/bin/env bash
set -euo pipefail

# These AUR recipe commits were reviewed for the Omarchy Cast dependency flow.
# Updating either pin requires checking its PKGBUILD and .SRCINFO first.
readonly WEBSOCKIFY_AUR_COMMIT="ad90a4f8885d8d1d4ba3033ae03ed91ec7e8226e"
readonly NOVNC_AUR_COMMIT="70c318c0d24f8de6c21ce936fd35726c5fa7063a"
readonly PACKAGES=(wayvnc openssl wl-clipboard novnc websockify)

if [[ ${EUID} -eq 0 ]]; then
  printf 'Run this installer as your regular desktop user, not as root.\n' >&2
  exit 1
fi

if command -v yay >/dev/null 2>&1; then
  exec yay -S --needed "${PACKAGES[@]}"
elif command -v paru >/dev/null 2>&1; then
  exec paru -S --needed "${PACKAGES[@]}"
fi

for tool in git makepkg pacman sudo; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    printf 'Required tool is missing: %s\n' "$tool" >&2
    exit 1
  fi
done

printf 'No yay/paru helper found.\n'
printf 'The two AUR packages will be built from pinned recipe commits.\n'
printf 'Package installation and any missing build dependencies will ask for confirmation.\n\n'

# Install runtime and AUR build prerequisites from the configured Arch repos.
sudo pacman -S --needed wayvnc openssl wl-clipboard inetutils base-devel git \
  python-build python-installer python-wheel python-setuptools \
  python-simplejson python-requests python-jwcrypto python-redis

build_root=$(mktemp -d "${TMPDIR:-/tmp}/omarchy-cast-aur.XXXXXX")
chmod 700 "$build_root"
trap 'rm -rf -- "$build_root"' EXIT HUP INT TERM

build_and_install_aur_package() {
  local package="$1"
  local commit="$2"
  local checkout="$build_root/$package"
  local -a artifacts=()

  printf '\n==> Fetching %s AUR recipe at %s\n' "$package" "$commit"
  git clone "https://aur.archlinux.org/${package}.git" "$checkout"
  git -C "$checkout" checkout --detach "$commit"

  printf '==> Building %s as the current user\n' "$package"
  (cd "$checkout" && makepkg --syncdeps --cleanbuild)

  mapfile -t artifacts < <(cd "$checkout" && makepkg --packagelist)
  if (( ${#artifacts[@]} != 1 )); then
    printf 'Expected one package artifact for %s, found %s\n' "$package" "${#artifacts[@]}" >&2
    return 1
  fi
  if [[ ! -f "${artifacts[0]}" || "$(basename "${artifacts[0]}")" != "$package-"* ]]; then
    printf 'The expected %s package artifact was not produced: %s\n' "$package" "${artifacts[0]}" >&2
    return 1
  fi

  printf '==> Installing the built %s package\n' "$package"
  sudo pacman -U --needed "${artifacts[@]}"
}

# noVNC depends on Websockify, so build and install Websockify first.
build_and_install_aur_package websockify "$WEBSOCKIFY_AUR_COMMIT"
build_and_install_aur_package novnc "$NOVNC_AUR_COMMIT"

printf '\nOmarchy Cast dependencies are installed. Close this terminal and refresh dependency detection in the plugin.\n'
