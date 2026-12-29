-- Match the edge of the launcher, with less light on unfocused windows.
local active = { colors = {
  "rgba(f1fbfff2)", "rgba(bad6ff96)", "rgba(c3b4ec54)", "rgba(d9ccff84)", "rgba(e6f7dbe5)"
}, angle = 35 }
local inactive = { colors = { "rgba(c6daff54)", "rgba(c4b4e82a)", "rgba(e0f4e94a)" }, angle = 35 }

hl.config({
  general = { col = { active_border = active, inactive_border = inactive } },
  group = { col = { border_active = active, border_inactive = inactive } },
  decoration = {
    shadow = {
      enabled = true, range = 19, render_power = 3,
      color = "rgba(07081755)", color_inactive = "rgba(06061033)",
    },
  },
})
