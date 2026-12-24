-- KHOJAH Sleek Glass Rice — Silky 144Hz Fluidity & Normal-Person Readability
-- Dynamically themed by Matugen (~/.config/theme/current/colors.conf)

local function read_colors()
  local colors = {}
  local f = io.open(os.getenv("HOME") .. "/.config/theme/current/colors.conf", "r")
  if f then
    for line in f:lines() do
      local k, v = line:match("%$([%w_]+)%s*=%s*(%S+)")
      if k and v then colors[k] = v end
    end
    f:close()
  end
  return colors
end

local colors = read_colors()
local active_border = colors.primary and { colors = { colors.primary, colors.secondary or colors.primary }, angle = 45 } or "rgba(33ccffee)"
local inactive_border = colors.outline or "rgba(595959aa)"

hl.config({
  general = {
    gaps_in = 4,
    gaps_out = 10,
    border_size = 1,
    col = {
      active_border = active_border,
      inactive_border = inactive_border,
    },
    layout = "dwindle",
    resize_on_border = true,
  },

  decoration = {
    rounding = 12,
    rounding_power = 2.4,

    -- Original deep frosted glass blur for full Matugen wallpaper glow
    blur = {
      enabled = true,
      size = 7,
      passes = 3,
      new_optimizations = true,
      xray = false,
      ignore_opacity = true,
      popups = true,
    },

    shadow = {
      enabled = true,
      range = 20,
      render_power = 3,
      color = "rgba(00000055)",
      color_inactive = "rgba(00000025)",
    },

    -- Original translucent glass opacity so Matugen & wallpaper colors bleed through
    active_opacity = 0.95,
    inactive_opacity = 0.86,
    fullscreen_opacity = 1.0,

    dim_inactive = true,
    dim_strength = 0.08,
  },

  animations = {
    enabled = true,
  },

  -- 144Hz RTX 3070 performance tuning: fullscreen VRR, direct scanout, zero-lag mouse drag/resize
  misc = {
    vrr = 2,
    animate_manual_resizes = false,
    animate_mouse_windowdragging = false,
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
  },

  render = {
    direct_scanout = 2,
  },

  -- Keep mouse exactly where you clicked when switching apps/workspaces (no center-screen warp)
  cursor = {
    no_warps = true,
    warp_on_change_workspace = 0,
    warp_on_toggle_special = 0,
  },
})

-- Pro-graded 144Hz curves: immediate impulse, silky expo-out landing, zero sluggishness
hl.curve("expoOut", { type = "bezier", points = { { 0.16, 1.0 }, { 0.3, 1.0 } } })
hl.curve("fluid", { type = "bezier", points = { { 0.22, 1.0 }, { 0.36, 1.0 } } })
hl.curve("gentle", { type = "bezier", points = { { 0.25, 0.9 }, { 0.3, 1.0 } } })

-- Graded 144Hz animations (~180-220ms crisp transitions)
hl.animation({ leaf = "windows", enabled = true, speed = 2.8, bezier = "expoOut", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.2, bezier = "gentle", style = "popin 90%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 2.6, bezier = "expoOut" })
hl.animation({ leaf = "border", enabled = true, speed = 4.5, bezier = "fluid" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 8, bezier = "gentle", style = "once" })
hl.animation({ leaf = "fade", enabled = true, speed = 2.5, bezier = "gentle" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 2.0, bezier = "gentle" })
-- Horizontal slide matches the left-to-right workspace pills on the top bar
hl.animation({ leaf = "workspaces", enabled = true, speed = 3.0, bezier = "expoOut", style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 2.8, bezier = "expoOut", style = "slidevert" })

-- Sleek border-only windows — disable hyprbars titlebars (minimize/maximize/close) on all windows
if hl.plugin and hl.plugin.hyprbars then
  hl.config({ plugin = { hyprbars = { enabled = false } } })
  hl.window_rule({ match = { class = ".*" }, ["hyprbars:no_bar"] = true })
end

-- Ghostty keeps razor-sharp 1.0 text opacity while using its own 0.40 frosted glass background
o.window("com.mitchellh.ghostty", { tag = "-default-opacity", opacity = "1.0 1.0" })

-- Frosted glass layer rules for Quickshell surfaces
hl.layer_rule({ match = { namespace = "qs-bar" }, blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-launcher" }, blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-settings" }, blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-capture" }, blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-dock" }, blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-mixer" }, blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-notes" }, blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-theme" }, blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-passprompt" }, blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-nowplaying" }, blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "qs-pet" }, blur = false, ignore_alpha = 0.01, no_anim = true, xray = 1 })

-- Spacious centered floating popups
o.window({ title = "^Bluetooth Manager$" }, { float = true, center = true, size = { 860, 560 } })
o.window({ class = "^(blueman-manager|org\\.pulseaudio\\.pavucontrol|pavucontrol)$" }, { float = true, center = true, size = { 900, 580 } })
o.window({ class = "^(org\\.quickshell|quickshell)$", title = "^Cava$" }, { float = true, center = true, size = { 440, 170 } })
o.window({ class = "^(org\\.quickshell|quickshell)$", title = "^Control Center$" }, { float = true, center = true, size = { 820, 660 } })
o.window({ class = "^(org\\.quickshell|quickshell)$", title = "^Activity Dashboard$" }, { float = true, center = true, size = { 840, 310 } })
