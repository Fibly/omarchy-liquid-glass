# Release history

## Regular app icons

- Removed the optional icon generator, replacement artwork and installer choice. All 18 components keep regular app icons.
- An update retires the old managed pack using the installation journal. See [Restoring regular app icons](docs/INSTALL.md#restoring-regular-app-icons) if you previously enabled it.

## 1.1.0

### Desktop

- Added separate [Files](docs/INSTALL.md#files) and [Lock](docs/INSTALL.md#lock-screen) choices. A full installation keeps both optional.
- Files includes the version-aware Folio launcher, native palette integration, chooser services and a system fallback.
- The optional clock and date use the desktop language. A wallpaper lens replaces the field paint when the image and graphics backend are ready. Narrow layouts preserve the reader inset and wrap longer prompts.
- The lock installer verifies the local service and visual assets before applying changes. `--status` flags changes in either the Omarchy implementation or the material.

### Portable kit

- Added a shared wallpaper lens for Qt Quick and WebGL 2, TypeScript declarations, a component catalog, a layout guide and an interactive material comparison.
- Added a live layout inspector, mirrored action layouts and a searchable CSS and Qt Quick token index. Fixed the snippet copy command. The published starter panel now uses `fg-stack` to align the switch, meter and action.
- Corrected the inspector’s final slider step on fractionally sized displays. A 272.8 px area now offers 272 whole pixels and restores the preferred width when the window grows.
- Kept a single rim after reloading a cached wallpaper shader. Strengthened focus indicators on light artwork, checked buttons and invalid fields.
- Reduced the additional ink in nested fields. Kept selected navigation markers visible during keyboard focus, including right-to-left navigation. Removed the remaining switch-track animation in reduced-motion mode.
- Added pixel checks for the packaged lens, native fallback and restoration. Browser checks now exercise the published layout recipe, real WebGL pixels and the CSS fallback.

### Upgrade

The first Files and Lock preview in [6c5e13d](https://github.com/Fibly/omarchy-liquid-glass/commit/6c5e13dbd0f19d57c3047280b3ef74dae2606fe6) used a dense field fill. If you installed that preview, refresh `lock` from your unlocked desktop using [the update instructions](docs/INSTALL.md#lock-screen). Files keeps its existing behavior. Refresh `files` if `--status` reports updated shared tokens. Existing projects can keep their control markup. Replace the portable files together and add the optional lens script only for image-backed controls.

## 1.0.0

Initial [modular release](https://github.com/Fibly/omarchy-liquid-glass/commit/a997a4983bea84cd6635019167d26dee977a8a19) with the Omarchy theme, desktop integrations, bar editor, wallpaper picker, launcher, design tokens, web and Qt Quick components, examples and setup prompts.
