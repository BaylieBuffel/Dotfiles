---- SETTINGS MENU ----
-- Applies what was changed in Quickshell's settings menu (SUPER+comma), on top of looks.lua, input.lua
-- and device-*.lua. The menu writes ~/.config/dotfiles/settings.lua (Settings.qml) and reloads
-- Hyprland; only changed settings are in there, so without the file everything stays as it is in
-- this repo.
local config = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local ok, s = pcall(dofile, config .. "/dotfiles/settings.lua")
if not ok or type(s) ~= "table" then
	s = {}
end

if s.gaps then
	hl.config({ general = { gaps_out = s.gaps, gaps_in = math.floor(s.gaps / 2) } })
end
if s.radius then
	hl.config({ decoration = { rounding = s.radius } })
end
if s.blur ~= nil then
	hl.config({ decoration = { blur = { enabled = s.blur, size = 6, passes = 2 } } })
end
if s.shadows ~= nil then
	hl.config({ decoration = { shadow = { enabled = s.shadows, range = 12, render_power = 3 } } })
end
if s.animations ~= nil then
	hl.config({ animations = { enabled = s.animations } })
end
if s.sensitivity then
	hl.config({ input = { sensitivity = s.sensitivity } })
end
if s.acceleration ~= nil then
	hl.config({ input = { accel_profile = s.acceleration and "adaptive" or "flat" } })
end
if s.naturalScroll ~= nil then
	hl.config({ input = { natural_scroll = s.naturalScroll, touchpad = { natural_scroll = s.naturalScroll } } })
end
if s.accents ~= nil then
	hl.config({ input = { kb_variant = s.accents and "intl" or "" } })
end

-- Blur behind the bar and its menus, once they are see-through. The threshold keeps it out of
-- the empty parts of their windows (rounded corners, the space between notifications).
if s.barTransparency or s.menuTransparency then
	hl.layer_rule({
		name = "shell-blur",
		match = {
			namespace = "^quickshell-(bar|startmenu|quick|settings|media|spotify|tray|clipboard|keybinds|wallpaper-picker|screenshot|lcd|level|notifications|keyboard)$",
		},
		blur = true,
		ignore_alpha = 0.1,
	})
end

for name, m in pairs(s.monitors or {}) do
	hl.monitor({ output = name, mode = m.mode, position = m.position, scale = m.scale, transform = m.transform })
end
