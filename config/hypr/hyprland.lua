local root = os.getenv("HOME") .. "/.local/share/island-desktop"
hl.env("OMARCHY_PATH", root)
hl.env("OMARCHY_PACKAGED_BIN_DIR", root .. "/bin")
hl.env("OMARCHY_SYSTEM_BIN_DIR", "")
hl.env("TERMINAL", "foot")
dofile(root .. "/default/hypr/bootstrap.lua")
package.path = os.getenv("HOME") .. "/.config/island-desktop/?.lua;" .. package.path
omarchy_preinstalled_bindings = false
require("default.hypr.omarchy")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.omacontrol")
hl.env("GDK_SCALE", "1")
-- Restore the original side-by-side arrangement only on the matching pair.
local function samePanel(port)
  local p = io.popen("grep -aq 'ROG PG279Q' /sys/class/drm/card*-" .. port .. "/edid 2>/dev/null && echo found")
  if not p then return false end
  local ok = p:read("*l") == "found"
  p:close()
  return ok
end
if samePanel("DP-1") and samePanel("DP-3") then
  hl.monitor({ output = "DP-1", mode = "2560x1440@150", position = "2560x0", scale = 1 })
  hl.monitor({ output = "DP-3", mode = "2560x1440@150", position = "0x0", scale = 1 })
  hl.config({ cursor = { default_monitor = "DP-3" } })
end
require("default.hypr.toggles")
hl.config({ decoration = { blur = { passes = 1 } } })
