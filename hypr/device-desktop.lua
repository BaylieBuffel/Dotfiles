---- DESKTOP PC ----
-- To pin a monitor down (`hyprctl monitors` lists the output names and modes):
--   hl.monitor({ output = "DP-1", mode = "2560x1440@165", position = "0x0", scale = 1 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
hl.monitor({ output = "DP-5", mode = "3440x1440@100", position = "2560x0", scale = "1" })
hl.monitor({ output = "DP-6", mode = "2560x1440@180", position = "0x0", scale = "1" })

hl.config({
	input = { accel_profile = "flat" },
	decoration = {
		shadow = { enabled = true, range = 12, render_power = 3 },
		blur = { enabled = true, size = 6, passes = 2 },
	},
})
