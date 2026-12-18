# What ~/.zshrc needs

Everything `.zshrc` uses, and how each distro gets it. On a fresh install, run
**one** script from this folder and it installs all of it, puts the dotfiles
back, and restores appimage-sync:

```sh
bash install-debian.sh    # Debian, Ubuntu, Mint, Pop!_OS ...
bash install-arch.sh      # Arch, EndeavourOS, CachyOS ...
```

Both scripts first ask about the optional parts (Wine, CUDA, Ollama, Spicetify),
then run without stopping. You can run them again safely.

## Always installed

| `.zshrc` line / feature | Needs | Debian / Ubuntu | Arch |
|---|---|---|---|
| the shell itself | zsh | `zsh` | `zsh` |
| zinit plugin manager (clones itself on first start) | git, curl | `git curl` | `git curl` |
| plugins: zsh-completions, zsh-autosuggestions, fast-syntax-highlighting, history-substring-search, OMZ sudo / git / colored-man-pages | nothing: zinit downloads them | – | – |
| OMZ `command-not-found` plugin | command-not-found database | `command-not-found` | `pkgfile` (+ `pkgfile-update.timer`) |
| OMZ `extract` plugin | archive tools | `unzip 7zip unrar tar xz-utils bzip2` | `unzip 7zip unrar tar xz bzip2` |
| `eval "$(starship init zsh)"` | Starship prompt | `starship` (official installer if your release lacks it) | `starship` |
| `eval "$(zoxide init zsh)"` | zoxide | `zoxide` | `zoxide` |
| `ls`, `ll`, `la`, `lsa`, `tree` aliases | eza | `eza` (eza's own apt repo if your release lacks it) | `eza` |
| `vi` alias | Neovim | `neovim` | `neovim` |
| `speedtest` alias | speedtest-cli | `speedtest-cli` | `speedtest-cli` |
| `anime` alias | ani-cli | `ani-cli` (GitHub script if your release lacks it) | `ani-cli` (AUR) |
| `paru-clean` alias | paru | – (Arch only) | `paru-bin` (built from AUR) |
| `python` alias + `. "$HOME/.local/bin/env"` | uv + Python 3.15 | uv's official installer, then `uv python install 3.15` | same (not pacman's `uv`: only the installer creates `~/.local/bin/env`) |
| `NVM_DIR` lines | nvm in `~/.nvm` + Node LTS | `git clone` nvm, `nvm install --lts` | same (pacman's `nvm` goes to `/usr/share/nvm`) |
| Go `PATH` line | Go | `golang-go` | `go` |
| `ll`, `git`, `grep` aliases, `mkcd`, `backup` functions | only basic tools | – | – |

## Optional (the scripts ask)

| `.zshrc` line / feature | Debian / Ubuntu | Arch |
|---|---|---|
| Wine controller variables (`WINE_GAMEPAD` ...) | `wine` | `wine` (scripts enable multilib) |
| CUDA block (`/opt/cuda`) | `ubuntu-drivers install` or `nvidia-driver`, plus `nvidia-cuda-toolkit` (goes to `/usr`, so the block stays off; that's fine) | `cuda` (goes to `/opt/cuda`); NVIDIA driver is up to you |
| `ollama-start` / `-stop` / `-status` aliases | `podman podman-compose` + Ollama's install script | `podman podman-compose ollama` (or `ollama-cuda`) |
| Spicetify `PATH` lines | Spicetify install script (install Spotify first) | `spotify spicetify-cli` (AUR) |

## Not in .zshrc, but restored too

| What | Debian / Ubuntu | Arch |
|---|---|---|
| Ghostty terminal (`.config/ghostty/`) | `ghostty` (Ubuntu); otherwise see ghostty.org | `ghostty` |
| Maple Mono font (Ghostty config uses it) | downloaded from GitHub to `~/.local/share/fonts` | `maplemono-variable` (AUR) |
| appimage-sync (see `appimage-sync/README.md`) | `squashfs-tools libfuse2t64` | `squashfs-tools fuse2` |
| `.zshrc`, `starship.toml`, Ghostty config | copied from this folder (old files backed up) | same |
| default shell | `chsh -s zsh` | same |

## Still manual

- **Antigravity** (the `agy` CLI; the "Added by Antigravity CLI installer" line):
  download from https://antigravity.google. It isn't in any official repo.
- **Open WebUI compose file**: the `ollama-start` alias expects
  `~/.local/share/open-webui/open-webui-compose.yaml`. It doesn't exist on this
  laptop right now, so there's nothing to back up. Make one if you use it.
- **Packages in `pacman.txt`** (desktop apps): not in the scripts yet. On Arch:
  `sudo pacman -S --needed - < pacman.txt`.

## Desktop apps from paru.txt (Arch only)

`install-arch.sh` asks "Desktop apps listed in paru.txt?". Say yes and it
installs every package in `paru.txt` with paru. To add or remove an app, just
edit `paru.txt`: one package name per line, `#` starts a comment. If one
package fails (renamed or removed from the AUR), the rest still install and
the script tells you which one to fix. It also turns on the `preload` service.

## Keeping this current

When you add a tool to `.zshrc`, copy the new `.zshrc` into this folder and add
the package to both scripts and to the tables above.
