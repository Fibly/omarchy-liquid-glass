# Customize the top bar

[Home](../README.md) · [Installation](INSTALL.md) · [Shortcuts and panels](USAGE.md)

Right-click an expansion arrow or empty space on the glass bar. You can also choose **Customize bar** in the resources panel, use the desktop menu with the wallpaper renderer installed, or run the following command.

```sh
omarchy-shell glassbar customize
```

The `bar` preset includes the editor, individually movable controls, system resources and numbered workspaces. The smaller `bar` component provides the editor and shell surfaces. Add `controls` to split the quick controls into individual widgets.

<p>
  <img src="images/editor.webp" alt="Layout on the left side of the bar, with a list of quick controls" width="44%">
  <img src="images/drawer.webp" alt="Drawer with a removed control, searchable available widgets and restore action" width="44%">
</p>

## Put one control beside the clock

1. Go to **Layout → Left** and find **Controls**. Individual controls appear indented underneath the popout.
2. Select **Stay awake** and choose **Left**. Its button now lives directly on the bar. The other controls stay inside the popout.
3. Drag its dotted handle to the row beside **Clock**. The insertion marker shows where the widget will land.
4. Select **Done**. The editor saves each change immediately. Undo is available before you close the editor.

To move it back, select **Stay awake → Controls**. A control can also live in **Tray**. The expansion arrow and its child widgets have separate positions. You can move the entire group with its children by moving the parent row.

## Place and restore widgets

| Task | How |
| --- | --- |
| Center workspaces | Select **Workspaces → Center**. The center view also has **Before center** and **After center** for neighboring items |
| Put meters next to the battery | Choose **Right**, add **System resources** with **+**, then drag it just before **Battery** |
| Keep a button out of sight | Select its minus button, or drag the handle onto the **Drawer** tab |
| Restore an item | Open **Drawer** and select its row under **Removed**. It returns to its saved position when possible |
| Place it somewhere else | Use **+** beside a specific section or popout, then select a widget in that filtered drawer |
| Restore an entire popout | Restore its parent in **Removed**. Children still saved for it come back in order. Items you already placed elsewhere stay there |
| Find a widget | Type its name in **Search widgets**. **Available** lists compatible installed widgets, including optional integrations you installed |
| Undo a move | Use the curved arrow or **Ctrl+Z**. The editor remembers up to 20 changes and discards stale undo history after an outside edit |

**Auto** means the widget can hide until it has something to show. A widget in the layout can be invisible when a device is disconnected, a session is inactive or its app is stopped. The drawer only places installed widgets. Use the [installer](INSTALL.md#component-catalog) to add the underlying plugin.

## Keyboard

| Key | Action |
| --- | --- |
| Tab | Switch between Layout and Drawer |
| Left / Right | Change the bar section in Layout |
| Up / Down | Select a widget or destination |
| Enter | Move the selected widget or add it from the drawer |
| Alt+Up / Alt+Down | Reorder within a section |
| Delete | Move the selected layout item to the drawer |
| Ctrl+Z | Undo the previous change |
| Escape | Cancel a drag, exit a placement, clear search or go back one level. From Layout it closes the editor |

## How settings travel

Omarchy stores the arrangement in `~/.config/omarchy/shell.json`. The editor keeps each widget's full configuration. Up to 96 recently removed entries live in `bar.removedWidgets`, including their original sections and positions. Returning a widget from this list preserves its settings after a shell restart. Removing the plugin itself retires its drawer records.

The five main sections are `left`, `centerBegin`, `center`, `centerEnd` and `right`. Omarchy's sixth section, `tray`, holds both popouts. A member of Controls carries `"popout": "controls"`. The editor splits the two lists while it is open. Nesting one popout inside another is disabled. If you uninstall Controls, unrelated widgets placed inside it move back to the tray.

The glass capsules are designed for the top edge. On narrow outputs the center group shifts to leave space for the outer groups. When three capsules no longer fit, they join into a single strip that scales down if necessary. Keep often-used controls on the bar and put occasional actions in a popout to preserve larger targets.
