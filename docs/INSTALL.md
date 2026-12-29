# Installing Liquid Glass

[Home](../README.md) · [Daily use](USAGE.md) · [Bar editor](BAR.md) · [Validation](VALIDATION.md)

The installer only writes user files. A plan runs first by default. You decide which parts to install and when to switch themes. To use just the web or Qt library, skip the installer and follow the [style guide](STYLE.md).

## Before you start

Use the desktop account with your normal home directory. This release expects Omarchy's standard `~/.config` and `~/.local` locations, Python 3.11 or later and a current Linux Omarchy installation. Git is needed for cloning. No root step or Python package installation is required.

- **Shell plugins and launcher** need the Quickshell generation of Omarchy with `qs`, `omarchy-shell` and version 1 `shell.json`. The launcher and optics also need Omarchy's Lua Hyprland bootstrap. The old Waybar configuration has a different format.
- **Wallpaper-aware components** use ImageMagick, inotify-tools and FFmpeg locally. Use Adwaita Sans and the standard Omarchy fonts to match the reference.
- **Launcher** uses Bash, `flock` and `notify-send`. Optional `socat` speeds up requests to the running process. The normal keyboard shortcut goes directly to the running launcher.
- **Optics** uses the acrylic variant in Omarchy's Hyprland build. With a different compositor build, omit `optics` unless it supports those settings. The installer checks for commands and expected files. Verify compositor compatibility with `hyprctl configerrors` after activation.

See the [tested versions](VALIDATION.md#environment) and [Quickshell startup notes](VALIDATION.md#quickshell-startup). The desktop plugins use Qt Quick 6.11 imports and were tested on Qt 6.12.1. The installer reads the system distribution from `$OMARCHY_PATH` or `/usr/share/omarchy`. It leaves that tree untouched.

## Preview a selection

```sh
git clone https://github.com/Fibly/omarchy-liquid-glass.git
cd omarchy-liquid-glass
python3 scripts/install.py --list
python3 scripts/install.py --choose --check --verbose
```

Enter names, menu numbers or presets separated by spaces. For example, enter `+wallpapers launcher` to try the gallery and launcher with your current colors and bar. Run the printed command to apply the plan. The [setup prompt](../prompts/SETUP.md) walks a local assistant through this process.

You can also use a preset directly. The two lines in each pair preview and then apply that choice. Run only the pairs you want. Additional selections build on what is installed.

```sh
# Colors and Denali wallpapers, with no change to bar plugins
python3 scripts/install.py --preset theme --check
python3 scripts/install.py --preset theme --apply

# Bar, quick controls, workspaces and resource meters
python3 scripts/install.py --preset bar --check
python3 scripts/install.py --preset bar --apply

# Wallpaper picker and desktop transitions
python3 scripts/install.py --preset wallpapers --check
python3 scripts/install.py --preset wallpapers --apply

# Launcher only
python3 scripts/install.py --components launcher --check
python3 scripts/install.py --components launcher --apply
```

For the complete reference desktop, select `full`. **The explicit `--layout glass` option resets bar positions and the drawer**, moves the bar to the top and sets the clock formats. It keeps existing city and weather settings. Omit that option or use `--layout keep` to adapt the current bar in place.

```sh
python3 scripts/install.py --preset full --layout glass --check --verbose
python3 scripts/install.py --preset full --layout glass --apply
```

### Component catalog

Use `--components` with one name or a comma-separated list. The first 13 components form `full`. Choose the remaining four separately.

| Name | Installs | Details |
| --- | --- | --- |
| `theme` | Lavender base palette, shell settings, wallpapers and preview | Switch separately with `omarchy-theme-set` |
| `optics` | Window edges, refraction, dispersion, shadow and motion | Compositor settings affect other windows too |
| `gtk` | GTK 3 and 4 menus and popovers | Applies when an app loads the user stylesheet |
| `bar` | Bar, editor, calendar, audio, battery and tray | Designed for the top edge |
| `controls` | Individually placeable switches | Requires `bar`. The `bar` preset includes both |
| `resources` | CPU, memory and storage meters plus detail panel | Placed beside power when present |
| `workspaces` | Numbered workspaces with a layout indicator | Can also run in the stock bar |
| `menu` | Omarchy menu service and optional button | Use the drawer to add the button if absent |
| `picker` | Wallpaper, image and theme gallery | Can use the stock wallpaper renderer |
| `transitions` | Background renderer and desktop context menu | Can use the stock picker |
| `launcher` | Super+Space command palette | Keeps the Omarchy menu on Super+Alt+Shift+Space |
| `notifications` | Notification service and lifetime outline | Replaces the shell's built-in service |
| `osd` | Volume, brightness and status overlays | Reuses existing system controls |
| `media` | Now playing and playback controls | Needs an MPRIS player. Spotify cover art can make a network request |
| `proton-pass` | Proton Pass shortcut | Opens an installed desktop or web app through `gio` or `gtk-launch` |
| `sidecast` | Screen sharing widget | Requires an existing Sidecast installation with CastMirror and DoubleTake, plus `avahi-browse` |
| `icons` | Optional icon set and folder icons | Built locally from Omarchy's Papercraft set with Node.js. Activate separately |

Optional integrations use applications already on your system. This repository includes the widgets, with no account profiles or third-party application binaries. Some components install a shared color reader even when the launcher or bar is absent. It disappears when its last consumer is removed.

## Activate

Follow the installer output for the parts you chose. Applying files never triggers a logout or an app restart. A new login loads the updated shell, compositor and launcher together.

1. If you installed `theme` and want to change the current colors **and wallpaper**, run `omarchy-theme-set fibly-liquid-glass`. To keep your current theme, skip this step.
2. For `optics` or `launcher` in an existing session, run `hyprctl reload config-only && hyprctl configerrors`. Check for new errors before continuing. If a setting is unsupported, remove `optics` using the steps below and reload again.
3. For shell plugins, start a new session or run `omarchy-restart-shell` **while unlocked**. Close any live popup first. A shell restart interrupts open panels and may interrupt transient notifications.
4. On first install, run `~/.config/quickshell/command-palette/toggle --warm` to start the launcher without showing it. For upgrades or removal, the next login replaces the previous process.
5. GTK apps pick up the new stylesheet on their next launch. To opt into the alternate icon set, run `omarchy-icons-set 'Liquid Glass'`.

Check the result. Skip checks for components you left out.

```sh
python3 scripts/install.py --status
hyprctl configerrors
omarchy-shell shell desktopReady
omarchy-shell glassbar customize
qs ipc -n -p "$HOME/.config/quickshell/command-palette" show
```

Expect a ready shell, an editor with **Layout** and **Drawer**, and a `palette` target. Test Super+Space twice. One launcher should open and close. If it opens alongside another launcher, check for a second custom binding before adding any shortcut.

## Updates and recovery

After reviewing and updating your checkout, run the installer with no component selection to refresh the existing set. On a new home the default is the theme alone. Leave out `--layout glass` during updates to keep your edits.

```sh
python3 scripts/install.py --status
python3 scripts/install.py --check --verbose
python3 scripts/install.py --apply
```

The private journal is in `~/.local/state/omarchy-liquid-glass/`. Keep it while you want to remove or roll back components. It can contain copies of your original settings. Keep those copies private.

- **Keep local changes.** An edited payload or a conflicting file stops the plan. Compare it first. Only add `--replace` if you have inspected the specific conflict and saved any edits you want to keep. The installer retains the pre-install version for removal. Shared configuration files and parent directories must be regular paths. Linked configurations require a manual merge.
- **Reverse the last transaction.** Preview `python3 scripts/install.py --rollback`, then repeat with `--apply`. This refuses to overwrite files changed after that transaction. Use component removal to merge later settings.
- **Remove a component.** Preview `python3 scripts/install.py --remove launcher`, then repeat with `--apply`. To remove the bar while keeping the independent meters and workspace widget, use `--remove bar,controls`. The required bar and its individual controls leave together.
- **Uninstall everything.** First switch to another installed theme if Liquid Glass is active. If its icon set is active, switch to your previous set or run `omarchy-icons-set Original`. Preview `python3 scripts/install.py --uninstall` and repeat with `--apply`. Follow the reload instructions for the affected parts. The journal remains available after uninstall.

### Where the files go

| Under your home directory | Purpose |
| --- | --- |
| `.config/omarchy/themes/fibly-liquid-glass/` | Selectable theme and photographs |
| `.config/omarchy/shell.json` | Bar placement, saved drawer contents and service choices |
| `.config/omarchy/plugins/fibly.*/` | Local plugin manifests and revision-specific UI files |
| `.config/quickshell/command-palette/` | Launcher, links to system shell types and shared wallpaper reader |
| `.config/hypr/` | `fibly-*.lua` and a bounded block in `hyprland.lua` |
| `.config/gtk-{3,4}.0/` | `fibly-glass.css` and a bounded import in `gtk.css` |
| `.config/omarchy/icons/liquid-glass/` and `.local/share/icons/FiblyGlass/` | Optional icon set |

To inspect a plan for a disposable profile, create an empty directory and pass `--home /path/to/profile`. Every subsequent installer command for that profile needs the same option. Shell and theme commands always affect their own running environment.
