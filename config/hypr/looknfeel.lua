-- Change the default Omarchy look'n'feel.

-- Opt another application in to Omarchy's standard transparency.
-- Find its class with: hyprctl clients
-- o.transparent_window("my-app")
-- o.transparent_window("my-app", "0.9 0.85") -- Custom active/inactive opacity.

-- https://wiki.hypr.land/Configuring/Basics/Variables/#general
-- hl.config({
--   general = {
--     -- No gaps between windows or borders.
--     gaps_in = 0,
--     gaps_out = 0,
--     border_size = 0,
--
--     -- Change to niri-like side-scrolling layout.
--     layout = "scrolling",
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#decoration
-- hl.config({
--   decoration = {
--     -- Use round window corners.
--     rounding = 8,
--
--     -- Dim unfocused windows (0.0 = no dim, 1.0 = fully dimmed).
--     dim_inactive = true,
--     dim_strength = 0.15,
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#animations
-- hl.config({
--   animations = {
--     -- Disable all animations.
--     enabled = false,
--   },
-- })

-- https://wiki.hypr.land/Configuring/Basics/Variables/#layout
-- hl.config({
--   layout = {
--     -- Avoid overly wide single-window layouts on wide screens.
--     single_window_aspect_ratio = { 1, 1 },
--   },
-- })

-- https://wiki.hypr.land/Configuring/Layouts/Scrolling-Layout/
-- hl.config({
--   scrolling = {
--     -- See only one column per screen instead of two.
--     column_width = 0.97,
--   },
-- })

-- Match Qt OutCubic with a linear time axis. Durations are in milliseconds.
hl.curve("islandCubic", { type = "bezier", points = { { 1/3, 1 }, { 2/3, 1 } } })
local function motion(leaf, ms, style, curve)
  hl.animation({ leaf = leaf, enabled = true, speed = ms / 100, bezier = curve or "islandCubic", style = style })
end
motion("global", 185)
motion("fade", 120)
motion("border", 145)
motion("layers", 185)
motion("fadeIn", 105)
motion("fadeOut", 105, nil, "almostLinear")
motion("windows", 185)
motion("layersIn", 145, "fade")
motion("layersOut", 115, "fade")
motion("windowsIn", 185, "popin 87%")
motion("windowsOut", 115, "popin 87%")
motion("fadeLayersIn", 105)
motion("fadeLayersOut", 105, nil, "almostLinear")
motion("workspaces", 185, "slidefade 15%")
motion("specialWorkspaceIn", 185, "slide top")
motion("specialWorkspaceOut", 145, "slide bottom")
