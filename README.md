# Liquid Glass for Omarchy

A modular desktop theme by Fibly. Keep the parts you like, from a single wallpaper picker to a top bar with editable popouts. The glass takes its tint from large areas of the wallpaper and uses vivid details for the active workspace, meters and focus rings.

[Install](docs/INSTALL.md) · [Customize the bar](docs/BAR.md) · [Style guide](docs/STYLE.md) · [Component API](docs/COMPONENTS.md) · [Setup prompt](prompts/SETUP.md) · [Design prompt](prompts/DESIGN.md)

![Liquid Glass on Denali at first light, with the calendar open and a reminder counting down](preview.png)

*The reference layout at 2× scale with a sample reminder and a hidden dock. Your dock preferences are preserved. The left capsule holds the clock and quick controls. The center keeps workspace numbers visible. The three little meters next to the battery open system resources.*

## Choose a starting point

Use a current Omarchy desktop with the Quickshell shell, version 1 shell settings and Lua Hyprland configuration. The installer runs as your desktop user. It previews changes by default.

```sh
git clone https://github.com/Fibly/omarchy-liquid-glass.git
cd omarchy-liquid-glass
python3 scripts/install.py --choose --check
```

Enter names, numbers or a preset. Review the plan and run the printed command to apply it. Selection is additive. Each of these is also a complete first install.

| I want | Choose | What changes |
| --- | --- | --- |
| Colors and wallpapers | `+theme` | Adds a selectable theme with two Denali photographs |
| The top bar | `+bar` | Bar, drawer, individual controls, workspaces and resource meters |
| Wallpaper browsing and motion | `+wallpapers` | Gallery, desktop menu and wallpaper transitions |
| A faster way to open sites and apps | `launcher` | Super+Space launcher with normal application icons |
| The desktop shown above | `+full` | All four, plus the Omarchy menu, notifications, status overlays, GTK menus and Hyprland optics |
| File browsing and dialogs | `files` | A local build of Folio with the desktop palette, previews and file chooser |
| Clock, date and a refracting lock field | `lock` | A visual extension assembled from your installed Omarchy lock |

**To match the screenshot**, use the commands below instead of the chooser. `--layout glass` replaces the positions and drawer contents. Omit it to keep your arrangement. The final command selects the theme and changes the wallpaper.

```sh
python3 scripts/install.py --preset full --layout glass --check
python3 scripts/install.py --preset full --layout glass --apply
omarchy-theme-set fibly-liquid-glass
```

Start a new session when convenient, or follow the [activation steps](docs/INSTALL.md#activate). The [installation guide](docs/INSTALL.md) covers all 18 components, prerequisites, backups, partial removal and rollback. Files, the lock extension, media controls, Proton Pass and Sidecast are opt-in. All components keep regular app icons. [Upgrading from the old icon pack](docs/INSTALL.md#restoring-regular-app-icons) explains how to restore the originals.

## Make the bar yours

Right-click an expansion arrow or run `omarchy-shell glassbar customize`. Move a single action out of **Controls**, reorder the **Tray**, or keep a rarely used widget in the **Drawer**. Selecting a removed widget restores its settings. [See the editor and keyboard controls](docs/BAR.md).

<p>
  <img width="44%" src="docs/images/editor.webp" alt="Layout editor showing individually movable controls">
  <img width="44%" src="docs/images/drawer.webp" alt="Drawer with Do not disturb ready to restore and a list of available widgets">
</p>

## Go straight to a website

Press **Super+Space**, type `omarchy.org` and press **Enter**. The selected row shows the actual destination before the browser opens. Local servers, ports, international domains and paths with spaces work too. [Read about search, favorites and keyboard shortcuts](docs/USAGE.md#launcher).

![Launcher offering to open https://omarchy.org](docs/images/launcher.webp)

## Change the light

Double-click the desktop to browse wallpapers. Press **G** for the grid or **Space** to preview. Press **Enter** to apply. The same layout picks up green accents from the aurora. [See wallpaper controls and rendering options](docs/USAGE.md#wallpapers).

![Wallpaper gallery with Aurora Ribbons selected and a green active marker](docs/images/wallpapers.webp)

## Files and the lock screen

Files carries the wallpaper color from the bar into the selected folder, sidebar and keyboard focus. The same material appears in previews, menus and Folio's Open and Save dialogs. [Check the supported Folio version and build locally](docs/INSTALL.md#files).

![Folio's grid view with the Pictures sidebar entry and Expeditions folder selected](docs/images/files.webp)

The clock follows Omarchy's language and time format. The field bends the wallpaper around its rim while the prompt, caret and reader icon stay sharp. The extension uses the native Omarchy input and authentication service. [Install or refresh the optional lock extension](docs/INSTALL.md#lock-screen) from an unlocked session.

![Lock screen preview with date, clock and the native password field over Denali](docs/images/lock.webp)

*The file browser uses a sample home. The lock preview simulates an available fingerprint reader.*

## Build another app in this style

Open [examples/index.html](examples/index.html) from the downloaded checkout. It runs offline with three backgrounds, keyboard navigation, a sample launcher and live controls for reduced motion and opaque panels. Expand **Inspect panel spacing** under Components to resize and mirror a settings panel. Search Design tokens by source name, CSS variable or Qt property. The preview uses sample data.

[![Interactive component reference showing the Iris palette and sample launcher](docs/images/reference.webp)](docs/STYLE.md)

- Compare the [wallpaper lens and fallback](docs/MATERIAL.md), measure [spacing and alignment](docs/PATTERNS.md) and check [control states and APIs](docs/COMPONENTS.md).
- Start with the [style guide](docs/STYLE.md) or hand a coding assistant the [design prompt](prompts/DESIGN.md).
- Copy the [web package](library/web/) or [Qt Quick module](library/qml/). Both use [the same design tokens](library/tokens.json). Neither requires Omarchy.
- On an Omarchy desktop, add the optional [Qt color reader](library/qt/glasspalette.h) to follow the same wallpaper colors as the bar. One panel binding shares the palette without decoding the image again.
- Try the matching [browser](library/examples/focus.html) and [Qt Quick](library/examples/Focus.qml) focus timers. Use `python3 library/build.py --check` to verify generated assets.

See [what changed in 1.1](CHANGELOG.md) for upgrade notes. The web package includes TypeScript declarations. Its optional lens renderer uses the same shader math as Qt Quick.

## Compatibility and credit

The desktop targets the Omarchy build listed in [validation](docs/VALIDATION.md). Real background refraction requires its acrylic-capable compositor and enabled blur. Apps that draw their own menus retain control of the interior. The web and Qt libraries document the fallback when backdrop sampling is unavailable.

Original code and design assets are available under the [MIT license](LICENSE). Keep the license and applicable upstream notices with copies. The desktop adaptations build on [Omarchy](licenses/Omarchy-MIT.txt), [Omapager](licenses/Omapager-MIT.txt) and [Folio](licenses/Folio-MIT.txt). See [photo credits and sources](backgrounds/README.md) for the National Park Service images.
