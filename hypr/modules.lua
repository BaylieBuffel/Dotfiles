---- MODULES ----
-- What was picked in install.sh, read from the file it writes (~/.config/dotfiles/modules.lua):
--   device      "desktop" or "deck": selects device-<name>.lua
--   has(name)   whether a module from modules/ is installed
local config = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local ok, saved = pcall(dofile, config .. "/dotfiles/modules.lua")
if not ok or type(saved) ~= "table" then
	saved = {}
end
local modules = saved.modules or {}

return {
	device = saved.device or "desktop",
	has = function(name)
		return modules[name] == true
	end,
}
