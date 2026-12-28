---- STREAMING DISPLAY ----
-- scripts/streamdisplay adds the headless display MOONDECK while a MoonDeck stream runs. It leaves
-- the resolution of the client in a file, so a config reload during the stream keeps it.
local NAME = "MOONDECK"
local WORKSPACE = "name:stream"

local ok, s = pcall(dofile, (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/streamdisplay.lua")
if ok and type(s) == "table" and s.mode then
	hl.monitor({ output = NAME, mode = s.mode, position = "auto-right", scale = 1 })
end
hl.workspace_rule({ workspace = WORKSPACE, monitor = NAME, default = true })

-- Steam sets SteamGameId for everything it starts, also native games and non-Steam shortcuts
local function from_steam(w)
	if w.class == "steam" or w.class:find("^steam_app_") or w.class == "gamescope" then
		return true
	end
	local f = w.pid and w.pid > 0 and io.open("/proc/" .. w.pid .. "/environ", "rb")
	if not f then
		return false
	end
	local env = "\0" .. (f:read("a") or "")
	f:close()
	return env:find("\0SteamGameId=[1-9]") ~= nil
end

-- New windows open on the focused display. This also catches those of Steam and its programs that
-- open while something else has focus.
hl.on("window.open", function(w)
	if not hl.get_monitor(NAME) or not w or (w.monitor and w.monitor.name == NAME) then
		return
	end
	if from_steam(w) then
		hl.dispatch(hl.dsp.window.move({ workspace = WORKSPACE, window = "address:" .. w.address }))
	end
end)
