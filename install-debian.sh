#!/usr/bin/env bash
# install-debian.sh: install everything ~/.zshrc needs on Debian / Ubuntu,
# then put the dotfiles and the appimage-sync setup back.
#
#   cd ~/Downloads/Personal-Linux-files   (wherever this repo lives)
#   bash install-debian.sh
#
# Safe to run again: installed things are skipped, and existing dotfiles are
# backed up (as <file>.backup-<date>) before being replaced.
# See REQUIREMENTS.md for what each package is for.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
MANUAL=()   # things to tell the user at the end

say()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m  ! %s\033[0m\n' "$*"; MANUAL+=("$*"); }
ask()  { local a; read -rp "$1 [y/N] " a; [[ $a == [yY]* ]]; }
has()  { command -v "$1" >/dev/null 2>&1; }
apt_try() { sudo apt-get install -y "$@"; }   # returns non-zero if a package is missing

[[ $EUID -eq 0 ]] && { echo "Run this as your normal user, not root (it uses sudo itself)."; exit 1; }

# ── Questions first, so the rest can run unattended ─────────────────────────
echo "Optional parts (core shell setup is always installed):"
ask "Wine (Windows games/apps, the WINE_* lines in .zshrc)?"        && WANT_WINE=1   || WANT_WINE=0
ask "NVIDIA driver + CUDA toolkit (the CUDA block in .zshrc)?"      && WANT_CUDA=1   || WANT_CUDA=0
ask "Ollama + Podman for Open WebUI (the ollama-* aliases)?"        && WANT_OLLAMA=1 || WANT_OLLAMA=0
ask "Spicetify (Spotify theming; needs Spotify installed first)?"  && WANT_SPICE=1  || WANT_SPICE=0

sudo -v

# ── 1. Core packages ────────────────────────────────────────────────────────
say "Updating package lists"
sudo apt-get update

say "Core packages"
# zsh + git/curl: shell itself, zinit bootstraps itself with git
# neovim (vi alias), speedtest-cli, zoxide, golang-go (Go PATH line)
# command-not-found (OMZ command-not-found plugin)
# unzip / 7zip / tar / xz / bzip2 (OMZ extract plugin)
# squashfs-tools (appimage-sync), fontconfig/gpg/wget (used below)
sudo apt-get install -y \
  zsh git curl wget gpg ca-certificates fontconfig \
  neovim speedtest-cli zoxide golang-go command-not-found \
  unzip 7zip tar xz-utils bzip2 \
  squashfs-tools
sudo update-command-not-found >/dev/null 2>&1 || true

# unrar is in non-free (Debian) / multiverse (Ubuntu); fine if missing
apt_try unrar || warn "unrar not installed (enable non-free/multiverse to get it). 'extract' still handles zip/7z/tar."

# fuse2 lets older AppImages start: libfuse2t64 on new releases, libfuse2 on old ones
apt_try libfuse2t64 || apt_try libfuse2 || warn "libfuse2 not installed: older AppImages may not start."

# ── 2. Tools that are missing from older Debian releases ────────────────────
say "eza (ls/ll/la/tree aliases)"
if ! has eza && ! apt_try eza; then
  echo "  eza not in your repos; adding the official eza apt repo"
  sudo mkdir -p /etc/apt/keyrings
  wget -qO- https://raw.githubusercontent.com/eza-community/eza/main/deb.asc \
    | sudo gpg --dearmor --yes -o /etc/apt/keyrings/gierens.gpg
  echo "deb [signed-by=/etc/apt/keyrings/gierens.gpg] http://deb.gierens.de stable main" \
    | sudo tee /etc/apt/sources.list.d/gierens.list >/dev/null
  sudo apt-get update && sudo apt-get install -y eza
fi

say "Starship (prompt)"
if ! has starship && ! apt_try starship; then
  curl -sS https://starship.rs/install.sh | sh -s -- -y
fi

say "ani-cli (anime alias)"
if ! has ani-cli && ! apt_try ani-cli; then
  sudo apt-get install -y mpv fzf aria2 yt-dlp ffmpeg patch grep sed
  sudo curl -fsSL https://raw.githubusercontent.com/pystardust/ani-cli/master/ani-cli -o /usr/local/bin/ani-cli
  sudo chmod +x /usr/local/bin/ani-cli
fi

say "Ghostty terminal + Maple Mono font (ghostty config)"
has ghostty || apt_try ghostty || warn "Ghostty not in your repos: see https://ghostty.org/docs/install/binary (Ubuntu: 'sudo snap install ghostty --classic')."
if ! fc-list | grep -qi "Maple Mono"; then
  tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/maple.zip" https://github.com/subframe7536/maple-font/releases/latest/download/MapleMono-Variable.zip
  mkdir -p ~/.local/share/fonts/MapleMono
  unzip -oq "$tmp/maple.zip" -d ~/.local/share/fonts/MapleMono
  rm -rf "$tmp"
  fc-cache -f >/dev/null
fi

# ── 3. Per-user tools (same on every distro) ────────────────────────────────
say "uv + Python 3.15 (python alias, '. ~/.local/bin/env' line)"
if [[ ! -x ~/.local/bin/uv ]]; then
  curl -LsSf https://astral.sh/uv/install.sh | sh     # also creates ~/.local/bin/env
fi
~/.local/bin/uv python install 3.15 --default || ~/.local/bin/uv python install 3.15

say "nvm + Node LTS (NVM_DIR lines)"
if [[ ! -s ~/.nvm/nvm.sh ]]; then
  # git install: unlike the curl installer it doesn't edit .zshrc
  git clone https://github.com/nvm-sh/nvm.git ~/.nvm
  git -C ~/.nvm checkout -q "$(git -C ~/.nvm describe --abbrev=0 --tags --match 'v[0-9]*' "$(git -C ~/.nvm rev-list --tags --max-count=1)")"
fi
( set +u; . ~/.nvm/nvm.sh; nvm install --lts )

# ── 4. Optional parts ───────────────────────────────────────────────────────
if (( WANT_WINE )); then
  say "Wine"
  sudo apt-get install -y wine || warn "Wine install failed: see https://gitlab.winehq.org/wine/wine/-/wikis/Debian-Ubuntu"
  apt_try wine64 || true
fi

if (( WANT_CUDA )); then
  say "NVIDIA driver + CUDA"
  if has ubuntu-drivers; then
    sudo ubuntu-drivers install || warn "ubuntu-drivers failed: install the NVIDIA driver from 'Additional Drivers'."
  else
    apt_try nvidia-driver || warn "nvidia-driver not installed (Debian needs contrib + non-free + non-free-firmware enabled)."
  fi
  # Debian puts nvcc in /usr/bin, so .zshrc's /opt/cuda block simply stays inactive
  apt_try nvidia-cuda-toolkit || warn "nvidia-cuda-toolkit not installed (needs contrib/non-free or multiverse)."
fi

if (( WANT_OLLAMA )); then
  say "Ollama + Podman"
  sudo apt-get install -y podman podman-compose
  has ollama || curl -fsSL https://ollama.com/install.sh | sh
  [[ -f ~/.local/share/open-webui/open-webui-compose.yaml ]] \
    || warn "ollama-start needs ~/.local/share/open-webui/open-webui-compose.yaml, which doesn't exist yet: write it yourself or ask Claude for one."
fi

if (( WANT_SPICE )); then
  say "Spicetify"
  if has spotify || [[ -d /usr/share/spotify ]] || flatpak list 2>/dev/null | grep -qi spotify; then
    curl -fsSL https://raw.githubusercontent.com/spicetify/cli/main/install.sh | sh
  else
    warn "Spicetify skipped: install Spotify first, then run: curl -fsSL https://raw.githubusercontent.com/spicetify/cli/main/install.sh | sh"
  fi
fi

# ── 5. Dotfiles + appimage-sync ─────────────────────────────────────────────
say "Dotfiles"
put() {   # put <file in repo> <destination>
  local src="$REPO/$1" dst="$2"
  [[ -e $src ]] || return 0
  mkdir -p "$(dirname "$dst")"
  if [[ -e $dst ]] && ! cmp -s "$src" "$dst"; then cp -p "$dst" "$dst.backup-$STAMP"; echo "  backed up $dst"; fi
  cp "$src" "$dst"; echo "  $dst"
}
put .zshrc                   ~/.zshrc
put .config/starship.toml    ~/.config/starship.toml
put .config/ghostty/config   ~/.config/ghostty/config
put .config/ghostty/keybinds ~/.config/ghostty/keybinds

say "appimage-sync (AppImages in ~/appimage go to the menu)"
mkdir -p ~/.local/bin ~/.config/systemd/user ~/appimage
install -m 755 "$REPO/appimage-sync/appimage-sync" ~/.local/bin/appimage-sync
cp "$REPO"/appimage-sync/systemd/appimage-sync.{path,service} ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now appimage-sync.path
~/.local/bin/appimage-sync || true

# ── 6. Default shell ────────────────────────────────────────────────────────
if [[ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]]; then
  say "Making zsh your default shell"
  chsh -s "$(command -v zsh)"
fi

# ── Done ────────────────────────────────────────────────────────────────────
MANUAL+=("Antigravity (agy CLI): download it from https://antigravity.google (not in any repo).")
say "Done. Log out and back in, then open Ghostty: zinit downloads the zsh plugins on first start."
echo "Still to do by hand:"
for m in "${MANUAL[@]}"; do echo "  - $m"; done
