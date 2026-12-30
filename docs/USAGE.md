# Daily use

[Install](INSTALL.md) · [Customize the bar](BAR.md) · [Style guide](STYLE.md)

Each section covers an optional component. You can keep your existing desktop, add one part and return to the installer later.

## Launcher

![A direct URL in the launcher](images/launcher.webp)

**Super+Space** toggles the launcher. **Super+Alt+Shift+Space** opens the Omarchy menu. The launcher uses your applications' normal icons. Its search results and shortcut hints update as you type.

| Try typing | Result |
| --- | --- |
| `omarchy.org` | Open `https://omarchy.org` |
| `example.org/Notes/Meeting 1?day=Fri` | Keep case, path and query. Encode the space as `%20` |
| `localhost:3000/demo` or `[::1]:8080` | Open a local HTTP server |
| `https://bücher.de` | Use the browser's international domain support |
| `yt night sky` | Offer a YouTube search |
| `twitch` | Show Twitch actions |
| `12 km to mi` | Convert units locally |
| `?` | Show the built-in help |

Check the highlighted destination, then press **Enter**. A complete address takes priority over fuzzy application matches. An explicit HTTP or HTTPS scheme is honored. Bare domains use HTTPS, with HTTP for loopback hosts. A single word can offer **Ctrl+Enter** to complete a `.com` address. Ordinary web search opens Google when you choose the search action.

- Use **F1** for help and **Ctrl+Tab** or **Ctrl+Shift+Tab** to change filters.
- Use arrows to move through results. Page Up and Page Down move by a page. Tab accepts a shortcut prefix when one is selected.
- Right-click an application or use **Ctrl+P** to pin or unpin it. Use **Ctrl+1** through **Ctrl+5** on the home view to launch a favorite.
- Escape backs out of filters and submenus, then closes the launcher.

The desktop keeps favorite IDs and local usage counts in `astral-pins.json` and `astral-app-usage.json` under your state directory, normally `~/.local/state`. The shortcut uses a resident process. Its first cold launch can take longer. To prepare it without opening a window, run `~/.config/quickshell/command-palette/toggle --warm`.

## Workspaces and panels

The active digit stays visible above a short accent mark. The small diagram following the numbers depicts **Tiling**, **Scrolling** or **Floating**. Select another digit to focus that workspace. Click the diagram or the already active number to cycle layouts. Scroll to move between workspaces.

The three bars beside the battery summarize CPU, memory and storage. Open **Resources** for percentages, network throughput and temperature when a compatible sensor is available. CPU is measured between samples. Memory uses the kernel's available-memory estimate. Storage refers to the filesystem containing your home directory. The panel reads local counters about once per second while open. It returns to a slower cadence when closed.

Click an expansion arrow for **Controls** or **Tray**. Choose the clock for the calendar. Switching directly to a different panel closes its predecessor. The [editor](BAR.md) lets you move one action at a time. Some actions require the corresponding device, service or privilege in Omarchy. The theme does not grant permissions.

## Wallpapers

![The wallpaper gallery showing the selected aurora image](images/wallpapers.webp)

With the background component installed, double-click an empty part of the desktop to open wallpapers. Double-right-click to choose a theme. A single right-click opens the desktop menu. You can open the installed gallery from a terminal too.

```sh
omarchy-theme-bg-switcher
```

| Key | In the wallpaper gallery |
| --- | --- |
| Left / Right or Shift+Tab / Tab | Previous or next image |
| Up / Down | Move by row in the grid |
| Home / End | First or last image |
| G | Switch between grid and large image |
| Space | Preview the selection |
| Enter | Apply the selected wallpaper |
| Escape | Back out of preview, search or grid before closing |

In the theme chooser, type to filter names and use the view button to change the grid. Wallpaper changes and theme changes are distinct. Changing the wallpaper updates the accent for participating glass surfaces. Choosing a theme also changes the base color set used by Omarchy and its applications.

### What determines the color

The [sampler](../components/common/wallpaper.py) groups similar colors by perceptual distance. It rewards prominent, colorful regions and discounts sparse outliers. Neutral scenes get a quieter treatment. A dominant color tints the material, and a more saturated companion lights the active markers. The image stays local. Consumers share a small session cache of up to 24 sampled palettes in `$XDG_RUNTIME_DIR`.

The bar normally publishes the current palette. In smaller installations, a lightweight shell service supplies it to standalone widgets. The launcher can sample independently. With `optics`, the compositor bends and blurs the backdrop while the foreground stays sharp. On machines with blur disabled, the dark tint and edges carry the contrast.

## Notifications, system overlays and menus

A timed notification shows its remaining lifetime along the edge. The moving end travels clockwise. A persistent notification can remain until dismissed. Volume and brightness keys use the same panel treatment with a live level bar. Hardware and existing Omarchy bindings determine which overlays are available.

Omarchy shell menus use the custom renderer. The GTK component styles compatible popovers and context menus. The compositor mask excludes faint client-side shadows from the refracted area, which prevents a second glass frame around many application menus. Applications such as Codex and ChatGPT may draw the inner menu, shortcuts and disabled rows themselves.

## Files

After [installing Files](INSTALL.md#files), open Folio with **Super+Shift+F** on the standard Omarchy bindings. The per-user build shares Folio's preferences and places. The active selection has an accent edge. In columns, a quieter shade shows how you got to the current folder.

| Action | Shortcut |
| --- | --- |
| Columns, list or grid | **Ctrl+1**, **Ctrl+2** or **Ctrl+3** |
| Edit the path | **Ctrl+L** |
| Search the folder | **/** |
| Preview the selection and return | **Space**, then **Escape** |
| Split the window and close the second pane | **Ctrl+Alt+N**, then **Ctrl+W** |
| See Folio's keyboard shortcuts | **?** |

With the desktop sampler running, open windows follow the current wallpaper. Without a published palette, they take the accent from the active Omarchy theme. Turn off compositor blur for solid surfaces or run `FIBLY_FILES_SOLID=1 folio`. For a one-off reduced-motion session, use `FIBLY_FILES_REDUCED_MOTION=1 folio`. Run `FIBLY_FILES_STOCK=1 folio` for a stock window.

## Lock screen

The [optional lock extension](INSTALL.md#lock-screen) uses the date and time format for the Omarchy language. The clock refreshes once a minute and clears space on short displays. The field remains centered. Its glass samples the wallpaper, with reflections confined to the rim. A configured reader gets the native indicator inside the trailing edge. The label keeps equal space on both sides. On narrow displays the field leaves a 16 px gutter and long prompts can wrap.

To see the design without locking, run `omarchy-shell lock preview` and click to dismiss. After an Omarchy update, check `python3 scripts/install.py --status` from your checkout. [Refresh or remove the local copy](INSTALL.md#lock-screen) from an unlocked session.

## Optional apps

The media widget reads local MPRIS state. For recognized Spotify artwork URLs it can fetch a cover image from `i.scdn.co`. Leave `media` unselected to skip that integration. The Proton Pass shortcut opens the installed application. Sidecast uses local discovery tools and the separate Sidecast installation for sharing. Refer to [component requirements](INSTALL.md#component-catalog) before enabling either one.
