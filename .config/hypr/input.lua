-- Keep only your personal input overrides here. Uncommented settings below
-- replace Omarchy's defaults.

-- Keyboard layout and options.
-- See https://wiki.hypr.land/Configuring/Basics/Variables/#input
hl.config({
  input = {
    -- English (US) and Arabic layouts, toggled with Alt + Shift or Super + Space (bound in bindings.lua)
    kb_layout = "us,ara",
    kb_options = "grp:alt_shift_toggle",

    -- Snappy keyboard repeat for fluid 144Hz navigation and typing
    repeat_rate = 45,
    repeat_delay = 250,

    -- Focus follows mouse smoothly
    follow_mouse = 1,

    -- Start with numlock on by default
    numlock_by_default = true,

    touchpad = {
      -- Use natural (inverse) scrolling
      natural_scroll = true,

      -- Control the speed of your scrolling
      scroll_factor = 1,
    },
  },
})

-- App-specific touchpad scroll speeds.
-- o.window("(Alacritty|kitty|foot)", { scroll_touchpad = 1.5 })
-- o.window("com.mitchellh.ghostty", { scroll_touchpad = 0.2 })

-- Enable touchpad gestures for changing workspaces.
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures/
-- hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

-- Enable touchpad gestures for moving focus (helpful on scrolling layout).
-- hl.gesture({ fingers = 3, direction = "left", action = function() hl.dispatch(hl.dsp.focus({ direction = "l" })) end })
-- hl.gesture({ fingers = 3, direction = "right", action = function() hl.dispatch(hl.dsp.focus({ direction = "r" })) end })
