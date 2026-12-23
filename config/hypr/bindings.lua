-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable all preinstalled app/webapp bindings, set:
--   omarchy_preinstalled_bindings = false

-- Add a new binding.
-- o.bind("SUPER + SHIFT + R", "SSH", "alacritty -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })

o.bind("SUPER + E", "File manager", { omarchy = "files" })
o.rebind("SUPER + SHIFT + S", "Screenshot", "omarchy-capture-screenshot")

-- Toggle Island search when Super is released on its own.
for _, key in ipairs({ "Super_L", "Super_R" }) do
  o.bind("SUPER + " .. key, "Island search", "qs ipc -c island call island toggleSearch || omarchy-shell omarchy.dock apps", { release = true })
end

-- Open the pill's system settings with Super+Space.
o.rebind("SUPER + SPACE", "Island system settings", "qs ipc -c island call island toggleSettings || omarchy-menu toggle root")

-- Open device controls within the island. Keep the original action if the service is stopped.
for _, entry in ipairs({
  { "A", "Audio", "audio", "audio" },
  { "B", "Bluetooth", "bt", "bluetooth" },
  { "D", "Display", "display", "monitor" },
  { "N", "Network", "network", "network" },
  { "P", "Power profiles", "profiles", "power" }
}) do
  o.rebind("SUPER + CTRL + " .. entry[1], "Island " .. entry[2], "qs ipc -c island call island toggleControl " .. entry[3] .. " || omarchy-shell shell toggle omarchy." .. entry[4])
end
for _, entry in ipairs({{"SUPER + CTRL + W","walls"},{"SUPER + CTRL + SPACE","walls"},{"SUPER + CTRL + T","themes"},{"SUPER + SHIFT + CTRL + SPACE","themes"},{"SUPER + ESCAPE","power"}}) do
  o.rebind(entry[1], "Island " .. entry[2], "qs ipc -c island call island openPanel " .. entry[2])
end
o.bind("SUPER + ALT + T", "Toggle island clock and temperatures", "qs -c island ipc call island toggleTemps")
