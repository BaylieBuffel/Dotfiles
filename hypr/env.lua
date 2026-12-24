---- ENV ----
local has = require("modules").has

hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Ice")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QS_ICON_THEME", "Papirus-Dark") -- app icons in the Quickshell start menu
if has("theme-qt6ct") then
	-- Qt apps take their style and dark palette from qt6ct (~/.config/qt6ct)
	hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
elseif has("theme-kde") then
	-- Qt apps follow the colour scheme and Breeze/Darkly style in ~/.config/kdeglobals
	hl.env("QT_QPA_PLATFORMTHEME", "kde")
end
if has("nvim") then
	hl.env("EDITOR", "/usr/bin/nvim")
	hl.env("VISUAL", "/usr/bin/nvim") -- some programs check this one first
end
