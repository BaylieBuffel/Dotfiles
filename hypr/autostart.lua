---- AUTOSTART ----
local modules = require("modules")
local has = modules.has

hl.on("hyprland.start", function()
	if has("theme-kde") then
		hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
	else
		hl.exec_cmd("systemctl --user start hyprpolkitagent")
	end
	-- Steam's Game Mode sets XDG_DESKTOP_PORTAL_DIR="" in the systemd user env (Plasma resets it,
	-- Hyprland doesn't). That hides every portal backend, so apps never get the dark colour-scheme
	-- preference from the Settings portal. Clear it, share the Qt theme and editor vars, restart the portal.
	hl.exec_cmd("systemctl --user unset-environment XDG_DESKTOP_PORTAL_DIR; systemctl --user import-environment QT_QPA_PLATFORMTHEME EDITOR VISUAL; systemctl --user restart xdg-desktop-portal")
	if has("fans") then
		-- OpenRGB server: finds the RGB devices once, so wallcolors (fan/mouse colour, the fan
		-- brightness slider) sets them in milliseconds instead of re-detecting every time
		hl.exec_cmd("openrgb --server >/dev/null 2>&1")
	end
	hl.exec_cmd("qs -c minimal")
	if has("steam") then
		local steam = modules.device == "deck" and "steam" or "steam -silent" -- starts in the tray
		if has("steam-input") then
			-- extest: Steam Input sends desktop mouse/keyboard via XTest, which only moves a cursor
			-- inside Xwayland that Hyprland doesn't show
			-- -cef-enable-debugging: opens the port on this computer that steamradial reads
			steam = "env LD_PRELOAD=/usr/lib/libextest.so " .. steam .. " -cef-enable-debugging"
		end
		hl.exec_cmd(steam)
	end
	if has("deskflow") then
		-- Qt only checks for a tray once, at startup: wait for Quickshell's, or there is no icon
		hl.exec_cmd("gdbus wait --session --timeout 30 org.kde.StatusNotifierWatcher; deskflow")
	end
	hl.exec_cmd("wl-paste --watch cliphist store")
	if has("spotify") then
		hl.exec_cmd("spotifyd")
	end
	if has("cooler-lcd") then
		hl.exec_cmd("tuflcd login") -- if "Start at login" is on in its menu
	end
	if has("easyeffects") then
		hl.exec_cmd("easyeffects -w")
	end
	hl.exec_cmd("hyprctl setcursor Bibata-Modern-Ice")
end)
