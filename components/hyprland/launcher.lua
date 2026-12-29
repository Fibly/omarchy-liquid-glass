-- Super+Space used to open the stock menu. Keep it on a separate shortcut.
-- Dispatch directly while the palette is running. Hyprland accepts a
-- global shortcut even if its owner has gone away, so keep a cold path.
local function command_palette()
  local runtime = os.getenv("XDG_RUNTIME_DIR")
  local display = (os.getenv("WAYLAND_DISPLAY") or "default"):match("[^/]+$")
  local ready = runtime and display and io.open(runtime .. "/fibly-palette-" .. display .. ".pid", "r")
  if ready then
    local pid = (ready:read(12) or ""):match("^(%d+)\n$")
    ready:close()
    local file = pid and io.open("/proc/" .. pid .. "/comm", "r")
    if file then
      local owner = file:read("*l")
      file:close()
      if owner == "qs" or owner == "quickshell" then
        hl.dispatch(hl.dsp.global("fibly:palette"))
        return
      end
    end
  end
  hl.exec_cmd('"$HOME/.config/quickshell/command-palette/toggle"')
end
o.rebind("SUPER + SPACE", "Command palette", command_palette)
o.bind("SUPER + ALT + SHIFT + SPACE", "Stock Omarchy menu", { menu = "root" })

o.exec_on_start('"$HOME/.config/quickshell/command-palette/toggle" --warm')
