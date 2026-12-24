---- INPUT ----
-- Device specific settings (touchscreen, mouse acceleration) are in device-*.lua
hl.config({
	input = {
		kb_layout = "us",
		follow_mouse = 1,
		touchpad = { natural_scroll = false },
	},
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
