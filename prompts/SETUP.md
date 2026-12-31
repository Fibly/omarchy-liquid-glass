# Set up Liquid Glass with a coding assistant

Use this prompt in a local coding assistant that can read your Omarchy configuration and run shell commands. Edit the three choices at the top. The defaults keep your current colors, wallpaper and bar arrangement.

```text
Components = bar,controls,resources,workspaces,picker,transitions,launcher,optics
Layout = keep
Switch theme and wallpaper = no

Install the selected parts of Fibly Liquid Glass for my current desktop user.

1. Use a local checkout of https://github.com/Fibly/omarchy-liquid-glass. If I
   already have a checkout, inspect its status and keep uncommitted work.
   Read README.md, docs/INSTALL.md and scripts/install.py. Show me the revision.
2. Read the actual Omarchy, Quickshell, Qt and Hyprland versions. Verify the
   shell uses version 1 JSON and the Lua bootstrap. Check the chosen modules
   with python3 scripts/install.py --list. Only add the pieces listed above.
   If I chose a preset, use --preset in place of --components.
3. Run the installer with --check --verbose and my layout in dry-run mode.
   Summarize the planned file changes and bindings. Keep my other widgets,
   GTK rules, launch commands and user preferences. Never run this installer
   as root. Keep the system Omarchy tree and authentication settings intact.
   Files and the lock extension are separate opt-ins, even with preset full.
   If I chose files, check the installed Folio release and the pinned source
   before the local build. Keep my default file manager and data. If I chose
   lock, use only the installer on an unlocked desktop. Keep Omarchy's native
   service, view and fingerprint helper byte-identical to the installed files.
   Confirm the lock preview includes the wallpaper lens and its compiled
   shader. A theme-only selection provides field colors without the lens.
4. If files conflict, show the specific paths and stop before replacing
   them. Never use --replace automatically. If I selected an incompatible
   combination or an optional app is missing, tell me which part needs work.
5. Apply the reviewed selection with --apply. Leave the layout on keep
   unless I explicitly selected glass. Switch using omarchy-theme-set
   fibly-liquid-glass only if theme is selected AND the switch above is yes.
   Otherwise keep my current theme and wallpaper. Keep regular app and
   folder icons. If the old icon pack is active, follow the restoration
   steps in docs/INSTALL.md. Only enable media or integrations I selected.
6. Follow docs/INSTALL.md for activation. If the session is locked, skip
   reloads and tell me what remains. Do not unlock, sign out, restart my
   apps, change system privileges or clear notifications to test the UI.
7. Verify --status, selected manifests, hyprctl configerrors and applicable
   shell IPC targets. Check that Super+Space opens only one launcher when
   installed. Check drawer restore, readable workspace digits and wallpaper
   selection if applicable. For files, check the launcher path, per-user
   build and chooser activation. For lock, verify the reported state and
   preview on an unlocked desktop. Confirm the image bends near the rim and
   text stays sharp. Check the native fallback if the renderer is unavailable.
   Keep reduced-transparency preferences. Never initiate a real lock or test login.
   Distinguish live checks from file-only checks.
   If the installation fails, preserve my latest edits. Preview --rollback
   against the transaction you just made before attempting any correction.
8. Report installed parts, preserved choices, backup location, all test
   results and any remaining activation steps. Include the exact commands
   to remove one selected component or undo this installation.
```

For the reference desktop, use `Components = preset full`, `Layout = glass` and `Switch theme and wallpaper = yes`. The glass layout resets bar placement and drawer contents. For the launcher alone, use `Components = launcher` and leave the other choices unchanged.

For file browsing and the clock, use `Components = files,lock`, or choose either independently. Review [Files](../docs/INSTALL.md#files) and [lock refresh instructions](../docs/INSTALL.md#lock-screen) before applying.

To build another application in the same style, use the separate [design prompt](DESIGN.md).
