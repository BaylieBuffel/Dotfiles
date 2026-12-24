---- STEAM DECK ----
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
-- Built-in screen is a portrait panel: rotate to landscape
hl.monitor({ output = "eDP-1", mode = "800x1280@90", position = "auto", scale = 1, transform = 3 })

hl.config({
	-- rotate the touchscreen to match the rotated display
	input = { touchdevice = { transform = 3, output = "eDP-1" } },
	-- saves battery/GPU
	decoration = {
		shadow = { enabled = false },
		blur = { enabled = false },
	},
})
