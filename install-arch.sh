#!/usr/bin/env bash
# install-arch.sh: install everything ~/.zshrc needs on Arch (and Arch-based
# distros like EndeavourOS / CachyOS), then put the dotfiles and the
# appimage-sync setup back.
#
#   cd ~/Downloads/Personal-Linux-files   (wherever this repo lives)
#   bash install-arch.sh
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

[[ $EUID -eq 0 ]] && { echo "Run this as your normal user, not root (it uses sudo itself)."; exit 1; }

# ── Questions first, so the rest can run unattended ─────────────────────────
echo "Optional parts (core shell setup is always installed):"
ask "Wine (Windows games/apps, the WINE_* lines in .zshrc)?"        && WANT_WINE=1   || WANT_WINE=0
ask "CUDA toolkit, /opt/cuda (the CUDA block in .zshrc)?"           && WANT_CUDA=1   || WANT_CUDA=0
ask "Ollama + Podman for Open WebUI (the ollama-* aliases)?"        && WANT_OLLAMA=1 || WANT_OLLAMA=0
ask "Spicetify (Spotify theming; installs Spotify too, from AUR)?" && WANT_SPICE=1  || WANT_SPICE=0
ask "Desktop apps listed in paru.txt (AUR)?"                        && WANT_PARU=1   || WANT_PARU=0

sudo -v

# ── 1. Repo packages ────────────────────────────────────────────────────────
if (( WANT_WINE )) && ! grep -q '^\[multilib\]' /etc/pacman.conf; then
  say "Enabling the multilib repo (Wine needs it)"
  sudo sed -i '/^#\[multilib\]/{s/^#//;n;s/^#//}' /etc/pacman.conf
fi

PKGS=(
  zsh git curl base-devel           # shell; zinit bootstraps itself with git; base-devel builds AUR packages
  eza                               # ls / ll / la / lsa / tree aliases
  starship zoxide                   # prompt, `z` jumping
  neovim                            # vi alias
  speedtest-cli                     # speedtest alias
  go                                # Go PATH line
  pkgfile                           # OMZ command-not-found plugin
  unzip 7zip unrar tar xz bzip2     # OMZ extract plugin
  squashfs-tools fuse2              # appimage-sync; fuse2 lets older AppImages start
  ghostty fontconfig                # terminal the config in .config/ghostty is for
)
(( WANT_WINE ))   && PKGS+=(wine)
(( WANT_CUDA ))   && PKGS+=(cuda)                         # installs to /opt/cuda, what .zshrc expects
(( WANT_OLLAMA )) && PKGS+=(podman podman-compose)
if (( WANT_OLLAMA )); then
  (( WANT_CUDA )) && PKGS+=(ollama-cuda) || PKGS+=(ollama)
fi

say "Repo packages"
sudo pacman -Syu --needed --noconfirm "${PKGS[@]}"

sudo pkgfile --update
sudo systemctl enable --now pkgfile-update.timer

# ── 2. paru + AUR packages ──────────────────────────────────────────────────
if ! has paru; then
  say "Building paru (AUR helper, paru-clean alias)"
  tmp="$(mktemp -d)"
  git clone https://aur.archlinux.org/paru-bin.git "$tmp/paru-bin"
  (cd "$tmp/paru-bin" && makepkg -si --noconfirm)
  rm -rf "$tmp"
fi

AUR=(
  ani-cli               # anime alias
  maplemono-variable    # "Maple Mono" font used in the ghostty config
)
(( WANT_SPICE )) && AUR+=(spotify spicetify-cli)

say "AUR packages"
paru -S --needed --noconfirm "${AUR[@]}"

if (( WANT_SPICE )); then
  # AUR spicetify needs write access to Spotify's folder
  sudo chmod a+wr /opt/spotify 2>/dev/null || true
  sudo chmod -R a+wr /opt/spotify/Apps 2>/dev/null || true
  warn "Spicetify: open Spotify once and log in, then run 'spicetify backup apply'."
fi

if (( WANT_PARU )); then
  say "Desktop apps from paru.txt"
  # one package per line; anything after # is a comment
  mapfile -t APPS < <(sed 's/#.*//; s/[[:space:]]//g; /^$/d' "$REPO/paru.txt")
  # all at once is fastest; if one fails, go one by one so the rest still install
  if ! paru -S --needed --noconfirm "${APPS[@]}"; then
    for p in "${APPS[@]}"; do
      paru -S --needed --noconfirm "$p" || warn "paru.txt: '$p' failed to install. Try 'paru -S $p' by hand."
    done
  fi
  # preload only does something while its service runs
  if pacman -Qq preload >/dev/null 2>&1; then sudo systemctl enable --now preload; fi
fi

# ── 3. Per-user tools (same on every distro) ────────────────────────────────
say "uv + Python 3.15 (python alias, '. ~/.local/bin/env' line)"
# official installer rather than pacman's uv: it creates ~/.local/bin/env, which .zshrc sources
if [[ ! -x ~/.local/bin/uv ]]; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
fi
~/.local/bin/uv python install 3.15 --default || ~/.local/bin/uv python install 3.15

say "nvm + Node LTS (NVM_DIR lines)"
# git install into ~/.nvm (pacman's nvm lives in /usr/share/nvm, which .zshrc doesn't look at)
if [[ ! -s ~/.nvm/nvm.sh ]]; then
  git clone https://github.com/nvm-sh/nvm.git ~/.nvm
  git -C ~/.nvm checkout -q "$(git -C ~/.nvm describe --abbrev=0 --tags --match 'v[0-9]*' "$(git -C ~/.nvm rev-list --tags --max-count=1)")"
fi
( set +u; . ~/.nvm/nvm.sh; nvm install --lts )

if (( WANT_CUDA )); then
  warn "CUDA needs the NVIDIA driver: install 'nvidia-open nvidia-utils' (or what the Arch wiki says for your card) if you haven't."
fi
if (( WANT_OLLAMA )) && [[ ! -f ~/.local/share/open-webui/open-webui-compose.yaml ]]; then
  warn "ollama-start needs ~/.local/share/open-webui/open-webui-compose.yaml, which doesn't exist yet: write it yourself or ask Claude for one."
fi

# ── 4. Dotfiles + appimage-sync ─────────────────────────────────────────────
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

# ── 5. Default shell ────────────────────────────────────────────────────────
if [[ "$(getent passwd "$USER" | cut -d: -f7)" != "$(command -v zsh)" ]]; then
  say "Making zsh your default shell"
  chsh -s "$(command -v zsh)"
fi

# ── Done ────────────────────────────────────────────────────────────────────
MANUAL+=("Antigravity (agy CLI): download it from https://antigravity.google (AUR has unofficial 'antigravity' packages).")
say "Done. Log out and back in, then open Ghostty: zinit downloads the zsh plugins on first start."
echo "Still to do by hand:"
for m in "${MANUAL[@]}"; do echo "  - $m"; done
