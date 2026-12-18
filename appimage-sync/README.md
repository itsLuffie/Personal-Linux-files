# AppImage auto-menu (appimage-sync)

Drop any AppImage into `~/appimage` and it shows up in the Start menu by itself.
Delete it from the folder and its menu entry goes away.

## What's in this folder

| File | Goes to | What it does |
|---|---|---|
| `appimage-sync` | `~/.local/bin/appimage-sync` | Python script. Reads the `.desktop` file and icon packed inside each AppImage (with `unsquashfs`, never runs the app) and writes `~/.local/share/applications/appimage-<name>.desktop`. Icons go to `~/appimage/icons/`. |
| `systemd/appimage-sync.path` | `~/.config/systemd/user/` | Watches `~/appimage` for changes. |
| `systemd/appimage-sync.service` | `~/.config/systemd/user/` | Runs the script (after a 3 s wait so downloads finish copying). |

## Setting it up again on a fresh install

Run these from inside this folder (`Personal-Linux-files/appimage-sync`):

```sh
# 1. Needed package: unsquashfs
sudo apt install squashfs-tools        # Ubuntu/Debian
# sudo dnf install squashfs-tools      # Fedora
# sudo pacman -S squashfs-tools        # Arch

# 2. Optional: lets older AppImages (fuse2 runtime) start
sudo apt install libfuse2t64           # Ubuntu 24.04+ (older Ubuntu: libfuse2)
# sudo dnf install fuse-libs           # Fedora
# sudo pacman -S fuse2                 # Arch

# 3. Put the files back
mkdir -p ~/.local/bin ~/.config/systemd/user ~/appimage
install -m 755 appimage-sync ~/.local/bin/appimage-sync
cp systemd/appimage-sync.path systemd/appimage-sync.service ~/.config/systemd/user/

# 4. Turn on the folder watcher
systemctl --user daemon-reload
systemctl --user enable --now appimage-sync.path

# 5. Build menu entries for anything already in ~/appimage
~/.local/bin/appimage-sync
```

Make sure `~/.local/bin` is on your `PATH` if you want to type `appimage-sync`
without the full path (the systemd unit uses the full path, so it works either way).

## Daily use

- Add an app: move the `.AppImage` file into `~/appimage`. Done.
- Remove an app: delete it from `~/appimage`.
- Menu entry looks wrong / icon missing: `appimage-sync --force` rebuilds all entries.
- Don't hand-write `.desktop` files for these apps; the script owns every
  `appimage-*.desktop` file it created.

## Checking it works

```sh
systemctl --user status appimage-sync.path     # should be "active (waiting)"
journalctl --user -u appimage-sync.service -e  # log of the last runs
ls ~/.local/share/applications/appimage-*      # generated menu entries
```

## Keeping this backup up to date

If you change the script or units, copy them back here:

```sh
cp ~/.local/bin/appimage-sync .
cp ~/.config/systemd/user/appimage-sync.{path,service} systemd/
```
