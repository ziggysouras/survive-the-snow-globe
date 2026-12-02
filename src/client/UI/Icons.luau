--!strict
-- OWNER: ui thread. Placeholder icons drawn from Frames (spec 13: no emoji in the game UI).
-- Each is a glossy Ink-outlined circle with a chunky glyph. When Morris's Gemini icons are uploaded,
-- put the asset ids in Icons.Images and every icon switches to the image automatically.

local Theme = require(script.Parent.Theme)

local Icons = {}

-- kind -> "rbxassetid://..." (empty = draw the placeholder)
Icons.Images = {
	Coin = "",
	Flake = "",
	Diamond = "",
	Gift = "",
	Shelf = "",
	Shop = "",
	Upgrade = "",
	Lock = "",
	Satchel = "",
	Boots = "",
	Magnet = "",
	Globe = "",
	Robux = "",
	Advent = "",
	Sell = "",
	Trail = "",
	Sun = "",
	Angel = "",
	Hug = "",
} :: { [string]: string }

local hex = Color3.fromHex
local BASE: { [string]: { Color3 } } = {
	Coin = { hex("#FFE27A"), hex("#F5A400") },
	Flake = { hex("#BDEFFF"), hex("#3FB8F0") },
	Diamond = { hex("#C9A4FF"), hex("#7B3FE6") },
	Gift = { hex("#FFE066"), hex("#FFAA1F") },
	Shelf = { hex("#5CC2FF"), hex("#1F7FE0") },
	Shop = { hex("#FF7DB8"), hex("#E23B86") },
	Upgrade = { hex("#A98BFF"), hex("#6A4EE0") },
	Lock = { hex("#C9D3E0"), hex("#7D8BA0") },
	Satchel = { hex("#BDEFFF"), hex("#3FB8F0") },
	Boots = { hex("#A98BFF"), hex("#6A4EE0") },
	Magnet = { hex("#FF7DB8"), hex("#E23B86") },
	Globe = { hex("#FFE066"), hex("#FFAA1F") },
	Robux = { hex("#6BE58A"), hex("#22A64B") },
	Advent = { hex("#6BE58A"), hex("#22A64B") },
	Sell = { hex("#6BE58A"), hex("#22A64B") },
	Trail = { hex("#BDEFFF"), hex("#3FB8F0") },
	Sun = { hex("#FFE066"), hex("#FFAA1F") },
	Angel = { hex("#F2F9FF"), hex("#9FD0FF") },
	Hug = { hex("#FF7DB8"), hex("#E23B86") },
}

local WHITE = Color3.new(1, 1, 1)

local function shape(
	parent: Instance,
	size: UDim2,
	pos: UDim2,
	color: Color3?,
	rot: number?,
	radius: UDim?,
	stroke: number?
): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.Position = pos
	f.Rotation = rot or 0
	f.BorderSizePixel = 0
	if color then
		f.BackgroundColor3 = color
	else
		f.BackgroundTransparency = 1
	end
	f.ZIndex = 3
	Theme.Corner(f, radius or UDim.new(0.2, 0))
	if stroke ~= 0 then
		Theme.Stroke(f, stroke or 2)
	end
	f.Parent = parent
	return f
end

local function s(x: number, y: number): UDim2
	return UDim2.fromScale(x, y)
end

local GLYPHS: { [string]: (Frame) -> () } = {
	Coin = function(f)
		shape(f, s(0.56, 0.56), s(0.5, 0.5), hex("#FFD24A"), 0, UDim.new(1, 0), 2.5)
		shape(f, s(0.12, 0.32), s(0.5, 0.5), hex("#F5A400"), 0, UDim.new(1, 0), 0)
	end,
	Flake = function(f)
		for _, r in { 0, 60, 120 } do
			shape(f, s(0.13, 0.68), s(0.5, 0.5), WHITE, r, UDim.new(1, 0), 2)
		end
	end,
	Diamond = function(f)
		shape(f, s(0.44, 0.44), s(0.5, 0.52), WHITE, 45, UDim.new(0.15, 0), 2.5)
	end,
	Gift = function(f)
		shape(f, s(0.56, 0.48), s(0.5, 0.58), hex("#FF7DB8"), 0, UDim.new(0.15, 0), 2.5)
		shape(f, s(0.64, 0.16), s(0.5, 0.36), hex("#FF7DB8"), 0, UDim.new(0.3, 0), 2.5)
		shape(f, s(0.13, 0.62), s(0.5, 0.52), WHITE, 0, UDim.new(0.3, 0), 0)
	end,
	Shelf = function(f)
		shape(f, s(0.44, 0.44), s(0.5, 0.5), hex("#FFE066"), 0, UDim.new(0.12, 0), 2.5)
		shape(f, s(0.44, 0.44), s(0.5, 0.5), hex("#FFE066"), 45, UDim.new(0.12, 0), 0)
	end,
	Shop = function(f)
		shape(f, s(0.3, 0.3), s(0.5, 0.36), nil, 0, UDim.new(1, 0), 3)
		shape(f, s(0.56, 0.42), s(0.5, 0.6), WHITE, 0, UDim.new(0.2, 0), 2.5)
	end,
	Upgrade = function(f)
		shape(f, s(0.18, 0.4), s(0.5, 0.62), WHITE, 0, UDim.new(0.3, 0), 2.5)
		shape(f, s(0.4, 0.4), s(0.5, 0.4), WHITE, 45, UDim.new(0.12, 0), 2.5)
	end,
	Lock = function(f)
		shape(f, s(0.3, 0.36), s(0.5, 0.38), nil, 0, UDim.new(1, 0), 3.5)
		shape(f, s(0.52, 0.38), s(0.5, 0.62), hex("#FFE066"), 0, UDim.new(0.2, 0), 2.5)
	end,
	Satchel = function(f)
		shape(f, s(0.58, 0.48), s(0.5, 0.58), hex("#C98A4B"), 0, UDim.new(0.3, 0), 2.5)
		shape(f, s(0.58, 0.2), s(0.5, 0.4), hex("#E0A868"), 0, UDim.new(0.3, 0), 2.5)
	end,
	Boots = function(f)
		shape(f, s(0.24, 0.42), s(0.42, 0.42), WHITE, 0, UDim.new(0.2, 0), 2.5)
		shape(f, s(0.48, 0.2), s(0.52, 0.66), WHITE, 0, UDim.new(0.4, 0), 2.5)
	end,
	Magnet = function(f)
		shape(f, s(0.16, 0.44), s(0.34, 0.44), WHITE, 0, UDim.new(0.2, 0), 2.5)
		shape(f, s(0.16, 0.44), s(0.66, 0.44), WHITE, 0, UDim.new(0.2, 0), 2.5)
		shape(f, s(0.48, 0.18), s(0.5, 0.66), WHITE, 0, UDim.new(0.4, 0), 2.5)
	end,
	Globe = function(f)
		local ball = shape(f, s(0.5, 0.5), s(0.5, 0.42), hex("#BDEFFF"), 0, UDim.new(1, 0), 2.5)
		Theme.Shine(ball, true)
		shape(f, s(0.5, 0.16), s(0.5, 0.74), hex("#C98A4B"), 0, UDim.new(0.3, 0), 2.5)
	end,
	Robux = function(f)
		shape(f, s(0.48, 0.48), s(0.5, 0.5), WHITE, 45, UDim.new(0.25, 0), 2.5)
		shape(f, s(0.18, 0.18), s(0.5, 0.5), hex("#22A64B"), 45, UDim.new(0.1, 0), 2)
	end,
	Advent = function(f)
		shape(f, s(0.58, 0.5), s(0.5, 0.56), WHITE, 0, UDim.new(0.15, 0), 2.5)
		shape(f, s(0.58, 0.16), s(0.5, 0.32), hex("#FF7DB8"), 0, UDim.new(0.3, 0), 2.5)
	end,
	Sell = function(f)
		shape(f, s(0.5, 0.5), s(0.5, 0.5), hex("#FFD24A"), 0, UDim.new(1, 0), 2.5)
		shape(f, s(0.12, 0.28), s(0.5, 0.5), hex("#F5A400"), 0, UDim.new(1, 0), 0)
	end,
	Trail = function(f)
		for i, x in { 0.3, 0.5, 0.7 } do
			shape(f, s(0.14, 0.14), s(x, 0.7 - i * 0.1), WHITE, 45, UDim.new(0.2, 0), 2)
		end
	end,
	Sun = function(f)
		shape(f, s(0.42, 0.42), s(0.5, 0.5), WHITE, 0, UDim.new(1, 0), 2.5)
	end,
	Angel = function(f)
		shape(f, s(0.36, 0.14), s(0.5, 0.28), nil, 0, UDim.new(1, 0), 3)
		shape(f, s(0.3, 0.3), s(0.32, 0.6), WHITE, 0, UDim.new(1, 0), 2.5)
		shape(f, s(0.3, 0.3), s(0.68, 0.6), WHITE, 0, UDim.new(1, 0), 2.5)
	end,
	Hug = function(f)
		shape(f, s(0.28, 0.28), s(0.4, 0.44), WHITE, 0, UDim.new(1, 0), 2.5)
		shape(f, s(0.28, 0.28), s(0.6, 0.44), WHITE, 0, UDim.new(1, 0), 2.5)
		shape(f, s(0.34, 0.34), s(0.5, 0.58), WHITE, 45, UDim.new(0.15, 0), 0)
	end,
}

-- A square icon of `kind`. size is pixels (offset) or a UDim2.
function Icons.Make(kind: string, size: number | UDim2): GuiObject
	local udim = if typeof(size) == "UDim2" then size else UDim2.fromOffset(size :: number, size :: number)
	local image = Icons.Images[kind]
	if image and image ~= "" then
		local img = Instance.new("ImageLabel")
		img.Name = kind .. "Icon"
		img.BackgroundTransparency = 1
		img.Image = image
		img.Size = udim
		img.ScaleType = Enum.ScaleType.Fit
		img.ZIndex = 4
		return img
	end

	local f = Instance.new("Frame")
	f.Name = kind .. "Icon"
	f.Size = udim
	f.ZIndex = 3
	local colors = BASE[kind] or BASE.Flake
	Theme.Fill(f, { Top = colors[1], Bottom = colors[2] })
	Theme.Corner(f, UDim.new(1, 0))
	Theme.Stroke(f, 3)
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = f
	local glyph = GLYPHS[kind]
	if glyph then
		glyph(f)
	end
	return f
end

return Icons
