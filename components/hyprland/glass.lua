local parts = ...
-- Omarchy owns blur.enabled and window opacity. Respect both switches,
-- including software rendering and reduced motion. Only change the material.
hl.config({
  decoration = {
    blur = {
      -- Keep translucent client-side menu shadows outside the glass mask.
      popups_ignorealpha = 0.60,
      variant = "acrylic", size = 6, passes = 2,
      brightness = 0.88, contrast = 1.02, noise = 0.0015,
      vibrancy = 0.32, vibrancy_darkness = 0.32, xray = false,
      acrylic = {
        refraction = 20.0, bulb = 14.0, clarity = 0.09,
        aberration = 0.06, tint = "rgba(48517026)",
      },
    },
  },
})

-- The optical backings are input-transparent and sized to their visible
-- glass. A higher order keeps them below the controls on the same layer.
hl.layer_rule({
  match = { namespace = "^fibly-(bar|palette|card)-lens$" },
  order = 10, blur = true, ignore_alpha = 0.045, no_anim = true,
})

if parts.bar then
  -- Native panel foregrounds use separate optical windows. A single blur
  -- pass on the optical surface leaves glyphs and highlights sharp.
  hl.layer_rule({
    match = { namespace = "^omarchy-keyboard-panel$" },
    blur = false, no_anim = true,
  })
end

if parts.bar then
  -- Composite each capsule with its controls. The alpha threshold excludes
  -- the clear spaces between capsules from the acrylic pass.
  hl.layer_rule({
    match = { namespace = "^omarchy-bar$" },
    blur = true, ignore_alpha = 0.24, no_anim = true,
  })
end

-- The launcher and fitted popups draw their glass in the same layer as
-- their controls so a close or reversal releases the whole card together.
local panels = {
  launcher = "omarchy-command-palette", menu = "omarchy-menu", notifications = "omarchy-notifications",
  osd = "omarchy-osd", bar = "fibly-glass-panel", transitions = "fibly-desktop-menu",
}
for name, ns in pairs(panels) do
  if parts[name] then
    hl.layer_rule({
      match = { namespace = "^" .. ns .. "$" },
      blur = true, ignore_alpha = 0.06, no_anim = true,
    })
  end
end

-- The app grid uses a low-alpha scrim on a full output. Only refract the
-- opaque part of that surface, leaving the surrounding wallpaper untouched.
hl.layer_rule({
  match = { namespace = "^omarchy-dock-apps$" },
  blur = true, ignore_alpha = 0.25, no_anim = false, animation = "fade",
})

-- Keep Omarchy's reduced-motion and workspace settings. Small changes of
-- scale and shorter focus fades leave the pointer close to the final target.
if hl.get_config("animations.enabled") then
  hl.curve("glassSettle", { type = "bezier", points = { { 0.18, 0.80 }, { 0.26, 1.0 } } })
  hl.curve("glassLeave",  { type = "bezier", points = { { 0.38, 0.00 }, { 0.68, 0.94 } } })
  local function motion(leaf, ms, curve, style)
    hl.animation({ leaf = leaf, enabled = true, speed = ms / 100, bezier = curve, style = style })
  end
  motion("windows",       154, "glassSettle")
  motion("windowsIn",     156, "glassSettle", "popin 97%")
  motion("windowsOut",     96, "glassLeave",  "popin 98%")
  motion("fadeIn",        101, "glassSettle")
  motion("fadeOut",        94, "glassLeave")
  motion("border",        143, "glassSettle")
  motion("layersIn",      136, "glassSettle", "fade")
  motion("layersOut",      96, "glassLeave",  "fade")
  motion("fadeLayersIn",  104, "glassSettle")
  motion("fadeLayersOut",  92, "glassLeave")
end

if parts.picker then
  -- The picker dims inactive windows slightly. Keep that scrim clear and
  -- refract only the sheet's rounded silhouette.
  hl.layer_rule({
    match = {namespace = "^omarchy-image-selector$"},
    blur = true, ignore_alpha = 0.425, no_anim = true,
  })
end
