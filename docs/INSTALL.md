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

Use `--components` with one name or a comma-separated list. The first 13 components form `full`. Choose the remaining six separately.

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
| `lock` | Localized clock, date and a wallpaper lens behind the native field | Uses a local copy of the installed Omarchy lock. Refresh after OS updates |
| `files` | Folio browser, preview windows, menus and file chooser | Builds the matching upstream source locally. Requires Folio 0.8.7 |

Optional integrations use applications already on your system. This repository includes the widgets, with no account profiles or third-party application binaries. Some components install a shared color reader even when the launcher or bar is absent. It disappears when its last consumer is removed.

### Restoring regular app icons

New installs keep your existing icon settings. Liquid Glass leaves system and application icon files in place. It draws the panels, selection and focus around the artwork.

If you previously enabled the old pack, run `omarchy icons set Original` to restore the icons supplied by each app. If you separately selected the pack in GTK or Qt, switch those settings back to your usual icon theme. Omarchy defaults to Adwaita. Reopen apps that cache icons.

For a previously installed pack, use `python3 scripts/install.py --status` to check the installer record. Review `python3 scripts/install.py --verbose` before applying the update. The next normal `--apply` retires the old managed files and restores any originals saved in the journal. Edited files receive the usual conflict check. Files installed outside this installer remain yours to manage.

### Files

Use this on an Omarchy desktop that already uses **Folio 0.8.7**. Check with `pacman -Q folio`. Keep your system package installed. Other versions need a corresponding patch. Skip this component on those machines.

The local build needs Git, CMake 3.21+, Make, a C++17 compiler, pkg-config, Qt 6.11+ Base and Declarative development files, Fontconfig, GIO, Wayland and zlib. The installer checks for these tools. Put `~/.local/bin` before `/usr/bin` in the desktop session's path. No system executable or MIME association changes.

```sh
python3 scripts/install.py --components files --check --verbose
python3 scripts/install.py --components files --apply
hyprctl reload config-only && hyprctl configerrors
command -v folio
```

The preview does no download or build. Apply fetches the [pinned Folio commit](https://github.com/omacom/folio/tree/ade02c9c91021435c20a1cafc5770debaf6e97b7), checks its revision and license, applies the [presentation patch](../components/files/folio.patch) and compiles in a temporary directory. To build offline, append `--files-source /path/to/folio` to both installer commands. The checkout must contain that commit. Local edits in it are ignored. Set `CMAKE_BUILD_PARALLEL_LEVEL=2` to reduce the build's memory use.

Open Files again. The command above should resolve to the launcher in `~/.local/bin`. User D-Bus services handle **Show in folder** and the Folio file chooser. Already running services keep their current version until they exit or you next log in. Applications that use a different chooser keep it.

**Updates.** A changed Folio package revision makes the launcher fall back to the packaged browser. Run `python3 scripts/install.py --status` and recheck compatibility before rebuilding. Run `/usr/bin/folio` to open the stock app directly. To remove the overrides, preview `python3 scripts/install.py --remove files`, then repeat with `--apply` and reload Hyprland.

### Lock screen

The `theme` component supplies fallback colors for Omarchy's standard field. Select `lock` for the clock, date and [wallpaper lens](MATERIAL.md). The extension also works with your current theme. The lens samples the image behind the field. It keeps the native password dots, reader glyph and feedback above the glass. Use the installer from an **unlocked Omarchy desktop**. Do not install the source folder as a standalone plugin.

```sh
python3 scripts/install.py --components lock --check --verbose
python3 scripts/install.py --components lock --apply
omarchy-shell shell desktopReady
omarchy-shell lock status
omarchy-shell lock preview
```

The last command opens Omarchy's non-locking preview. Click to dismiss it. A preview checks appearance. It cannot verify a password or fingerprint reader.

The installer copies your installed Omarchy service, view and fingerprint helper byte for byte into a versioned local plugin. The clock and lens load separately and accept no input. The installer includes the same `GlassLens.qml` and compiled shader as the Qt library. Missing assets stop the installation before changes are written. Omarchy runs this local copy in place of `omarchy.lock` with the same authentication capability. The installer leaves the system plugin, PAM configuration, password settings and idle timer untouched. It stops if the built-in service is already disabled, a user `[lock]` table would conflict or the active lock state cannot be verified.

**Upgrade from the first clock preview.** Run `python3 scripts/install.py --status` from the new checkout. From an unlocked session, run the lock preview plan and apply commands above. A field-only color change cannot install the renderer. The installer updates its bounded color override and replaces the versioned plugin. It preserves unrelated shell settings and leaves Files alone. Start a new session for a refreshed service already in memory.

**Check the result.** In the non-locking preview, a pattern behind the field should remain visible and bend at the edges. For a uniform image, look for the single pearl rim. Software rendering keeps the native border and a light extra tint on the darkened image. An absent image keeps a higher-density fallback. A fully opaque host lock background suppresses the lens. See the [material comparison](../examples/index.html#material) for the different states.

**After Omarchy updates**, run `python3 scripts/install.py --status` and repeat the lock install while unlocked to refresh the local copy. Omarchy keeps a loaded service in memory. Start a new session to pick up a refreshed copy. If the host interface has changed, return to the system service using `python3 scripts/install.py --remove lock --apply` from an unlocked desktop. Check `omarchy-shell lock status` again. Removing the extension keeps the active theme's standard field colors.

## Activate

Follow the installer output for the parts you chose. Applying files never triggers a logout or an app restart. A new login loads the updated shell, compositor and launcher together.

1. If you installed `theme` and want to change the current colors **and wallpaper**, run `omarchy-theme-set fibly-liquid-glass`. To keep your current theme, skip this step.
2. For `optics`, `launcher` or `files` in an existing session, run `hyprctl reload config-only && hyprctl configerrors`. Check for new errors before continuing. If a setting is unsupported, remove the corresponding component using the steps below and reload again.
3. For shell plugins, start a new session or run `omarchy-restart-shell` **while unlocked**. Close any live popup first. A shell restart interrupts open panels and may interrupt transient notifications.
4. On first install, run `~/.config/quickshell/command-palette/toggle --warm` to start the launcher without showing it. For upgrades or removal, the next login replaces the previous process.
5. GTK apps pick up the new stylesheet on their next launch.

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
- **Uninstall everything.** First switch to another installed theme if Liquid Glass is active. Preview `python3 scripts/install.py --uninstall` and repeat with `--apply`. Follow the reload instructions for the affected parts. The journal remains available after uninstall.

### Where the files go

| Under your home directory | Purpose |
| --- | --- |
| `.config/omarchy/themes/fibly-liquid-glass/` | Selectable theme and photographs |
| `.config/omarchy/shell.json` | Bar placement, saved drawer contents and service choices |
| `.config/omarchy/plugins/fibly.*/` | Local plugin manifests and revision-specific UI files |
| `.config/omarchy/shell.toml` | Optional bounded block of lock field colors |
| `.local/bin/folio` and `.local/lib/omarchy-liquid-glass/folio` | Version-aware launcher and per-user build |
| `.local/share/dbus-1/services/` and `.local/share/licenses/omarchy-liquid-glass/files/` | Two Folio activation files and both MIT notices |
| `.config/quickshell/command-palette/` | Launcher, links to system shell types and shared wallpaper reader |
| `.config/hypr/` | `fibly-*.lua` and a bounded block in `hyprland.lua` |
| `.config/gtk-{3,4}.0/` | `fibly-glass.css` and a bounded import in `gtk.css` |

To inspect a plan for a disposable profile, create an empty directory and pass `--home /path/to/profile`. Every subsequent installer command for that profile needs the same option. Shell and theme commands always affect their own running environment.
