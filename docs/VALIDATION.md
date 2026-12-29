# Validation

[Home](../README.md) · [Installation and recovery](INSTALL.md) · [Design checks](STYLE.md#production-checks)

Use a clean checkout for the repeatable checks. Run interactive checks in a disposable desktop profile with the intended display scale, user permissions, input devices and compositor. Avoid restarting the shell during a locked session.

## Environment

The release was exercised on Omarchy 4.6.3 with Hyprland 0.57.2, Quickshell 0.3.2.r7.g2b4501a and Qt 6.12.1. These identify the tested environment. Other shell or compositor generations can have different plugin interfaces. The tools used to build and test the release included Python 3.14, Node.js 26 and Qt Shader Tools 6.12.1.

## Automated checks

Run these from the repository root. They use temporary homes for installer operations. They do not activate a theme on your desktop.

```sh
python3 scripts/check.py
python3 scripts/check.py --all
```

- The core run needs Python 3.11+, a recent Node.js with the built-in test runner and Bash. It verifies generated assets, release links, manifests, installer behavior, color selection, panel logic, timer behavior and the web kit.
- The installer tests cover 5,120 valid combinations of shell plugins and layout choices, including the reference layout when the bar is selected. In memory, they also check 29,696 single-plugin removal paths. These counts describe configuration tests. The session checks below exercise representative selections with a running compositor.
- `--all` also uses `luac`, Qt Shader Tools, Qt declarative tooling, Qt Quick, Qt Test, Qt SVG and a Chromium-family browser. The Qt commands are `qmlcachegen`, `qmllint`, `qml6` and `qmltestrunner`. Pass `--browser /path/to/chromium` if autodetection fails.
- On a machine with `omarchy-plugin-validate`, the full check also runs Omarchy's own validator against every source manifest.
- The full run compiles desktop QML and JavaScript, validates Lua syntax, rebuilds both shader packages and compares them byte for byte. It runs the launcher parser inside Qt, exercises the Qt components and inspects browser examples at 320, 390, 768 and 1440 pixels. Runtime imports from the Omarchy host still require a shell session.
- The Qt bar test measures the actual chevron shapes at 80 combinations of direction, expansion and surface width. It includes a reversal and a width of zero during plugin replacement. The icon canvas must remain centered and measurable even before the compositor assigns a size.
- The native integration test in the full run requires a C++17 compiler, `pkg-config`, the Qt 6 Gui, Qml and Test development files and ImageMagick. Run `python3 library/tests/native.py` to exercise it separately. The desktop sampler reads both Denali images. A Qt panel and button follow those results through atomic replacements, malformed input, deletion and a new publication.

To supply a specific shader compiler, run `QSB_BIN=/path/to/qsb python3 scripts/shaders.py --check`. Qt Shader Tools versions can emit different bytes. Keep the release version for comparison. To deliberately regenerate after editing a shader, run `python3 scripts/shaders.py` and inspect the change. For design tokens, use `python3 library/build.py` followed by `python3 library/build.py --check`.

### Test a clean installation without activating it

The following example writes inside one temporary directory. It requires the Omarchy prerequisites for the full preset and checks both idempotence and recovery.

```sh
profile=$(mktemp -d)
python3 scripts/install.py --home "$profile" --preset full --layout glass --check
python3 scripts/install.py --home "$profile" --preset full --layout glass --apply
python3 scripts/install.py --home "$profile" --status
python3 scripts/install.py --home "$profile" --check
python3 scripts/install.py --home "$profile" --remove bar,controls --apply
python3 scripts/install.py --home "$profile" --rollback --apply
python3 scripts/install.py --home "$profile" --uninstall --apply
python3 scripts/install.py --home "$profile" --status
```

The second plan should report zero file changes. Removing the bar should leave independent components installed. Rollback should restore the reference bar. The final status should report no installed components. The private backup journal remains under the test profile.

## Desktop acceptance checks

These checks were exercised separately in isolated Wayland sessions. Screenshots in this repository use the included Denali photographs, a sample reminder, simulated devices and a hidden dock. The installer preserves your own dock preferences.

| Surface | Exercise | Expected result |
| --- | --- | --- |
| Modularity | Start from stock. Install each independent component, then the bar preset, a set without the bar, the full preset and all optional integrations | Only selected plugins and shared helpers load. No duplicate stock and custom service |
| Bar geometry | Open both popouts on compact and high-DPI outputs. Change workspaces and click a moving handle twice | Separate capsules when space allows, a single strip on very narrow screens, stable hit areas, visible digits and no arrow spin |
| Plugin replacement | Load a second copy of the bar in a test profile, then switch back to the cached copy with media active. Open both drawers again | The clock, chevrons, meters and power symbol stay on one centerline. Compare the visible strokes to the click targets, since a stale icon measurement can leave the target in the correct place |
| Suspended output | In a test session, stop delivering frames with one indicator pinned. Let a delayed forecast populate the weather widget. Resume rendering and expand the controls | Weather occupies its own slot before the first new frame. The controls remain beside it through expansion and collapse |
| Editor | Move a control into Tray and back. Remove one group. Undo, then remove a custom widget, reload and restore it | Order and nested settings survive. Undo never overwrites an unrelated layout edit |
| System panels | Open the calendar, resources, battery and volume. Switch between panels mid-animation. Click away, use Escape and reopen | The rim and content disappear together. The invisible panel no longer takes clicks |
| Launcher | Use the first cold shortcut, alternate open and close, type and immediately submit an address, then try a matching app | One palette, normal app icons, fresh results and a visible destination. Focus returns on close |
| Gallery | Test a single image, a large collection, an unreadable file and alternating wallpaper selections | No blank intermediate sheet, stuck preview, wrong final color or delayed menu covering another window |
| Color | Switch from First Light to Aurora Ribbons and back with and without the bar | Coral and bright green accents, consistent across participating surfaces. Text remains readable over both |
| Menus | Right-click uncovered wallpaper and a text field in GTK and a Chromium client. Test the edges of the screen | One fitted outer silhouette. Client-rendered menus retain their own content styling |
| Alerts | Raise a volume or brightness overlay and send a timed sample notification. Expand the deck and dismiss | Themed level bar and icon, clockwise expiry and consistent pause and dismissal |
| Reduced motion | Turn on the host's reduced-motion setting, repeat menu, picker and panel actions | No dependency on a completion animation to release input or update the final state |
| Library | Exercise the offline reference and both timers with mouse and keyboard. Check contrast, focus order, solid surfaces and narrow windows | Controls stay visible and usable. Host-provided accessibility tools report useful names and actions |

The geometry pass covered 640×480, 800×600, 1280×720 and 1920×1080 at 100%, 1920×1080 at 125%, 1440×900 at 150% and 2560×1440 at 200%. Use the actual compositor and GPU for a final performance check on a different machine. Timing varies with the driver, frame rate, scale, wallpaper decoder and running applications.

### Quickshell startup

During the initial cold-start tests, Omarchy's Quickshell build `0.3.2.r7.g2b4501a-15` intermittently exited while resolving QML imports. A captured trace matched the directory comparison and URL interception frames in [Omarchy issue 16167](https://github.com/omacom/omarchy/issues/16167#issuecomment-7975596197). The issue affects the host process. A separate test build with the [proposed scanner fix](https://github.com/omacom/omarchy-pkgs/pull/1667) completed 64 consecutive starts. The theme does not install or modify Quickshell.

The installer now supplies each module's `qmldir` type list, and the plugins declare Omarchy's Qt Quick 6.11 import level explicitly. When the bar or standalone color service is present, the installer also lists its selected sibling modules in `ShellImports.qml`. This lets Omarchy discover those directories together before the panels and widgets load. No optional widget is instantiated by this file. The installer rebuilds the list on component changes.

With that loading order and the original host binary, 280 cold starts completed in the isolated sessions. These included 158 with the full preset, 54 with every optional integration, 36 with a selection using the stock bar and 32 with the smaller custom bar configuration.

This packaging change reduces overlapping discovery. It cannot repair the host's threading behavior. If a startup fails, keep the Quickshell report and compare the stack with the linked issue. Check the source paths of QML errors separately. Never restart a locked shell to investigate a theme.

### Check integrations on the destination machine

- Run `hyprctl configerrors` and `omarchy-shell shell desktopReady`. Inspect the installed plugin IDs with `omarchy-shell shell listPlugins`. Use `python3 scripts/install.py --status` to see how the running shell changed the installed files.
- A stock Omarchy audio panel produced a `volumeSink` binding warning in the isolated PipeWire setup, including on the unmodified shell. Check the file path for any warning. A new diagnostic in a `fibly.*` plugin needs investigation.
- Offline sessions cannot verify external accounts, remote devices or a real screen-sharing receiver. The test audio devices, battery and tray items exercise the UI without changing a user's output volume, power profile or authentication settings. Check your own device availability before relying on those integrations.
- App-rendered content may vary by toolkit. A compositor can shade the backing and exclude transparent shadows. Internal fonts, menus and shortcuts still belong to the app. The portable libraries document their own optical fallbacks in the [style guide](STYLE.md#edges-and-refraction).
