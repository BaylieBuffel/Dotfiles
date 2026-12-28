-- Minimal Hyprland config for a desktop PC (Arch) and a Steam Deck (CachyOS)
-- Docs: https://wiki.hypr.land/configuring/
--
-- Each section lives in its own file next to this one:
--   modules.lua    the device and modules picked in install.sh (shared by the others)
--   programs.lua   terminal / launcher names (shared by the others)
--   env.lua        environment variables
--   autostart.lua  programs started with Hyprland
--   looks.lua      gaps, borders, rounding, animations
--   input.lua      keyboard, mouse, touchpad, gestures
--   device-*.lua   displays and everything else that differs per device (only one is loaded)
--   settings.lua   what was changed in Quickshell's settings menu (wins over the files above)
--   keys.lua       keybinds
--   rules.lua      window rules
--   stream.lua     the headless display for MoonDeck streams

require("env")
require("autostart")
require("looks")
require("input")
require("device-" .. require("modules").device)
require("settings")
require("keys")
require("rules")
require("stream")
