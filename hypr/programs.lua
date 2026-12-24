-- Programs shared by the other config files: local programs = require("programs")
local has = require("modules").has
local home = os.getenv("HOME")

return {
	home = home,
	terminal = "kitty",
	menu = "qs -c minimal ipc call menu toggle", -- SUPER+R opens the Quickshell start menu
	browser = has("librewolf") and "librewolf" or "firefox",
	files = has("luciole") and "luciole" or "xdg-open " .. home,
	claude_desktop = "claude-desktop",
}
