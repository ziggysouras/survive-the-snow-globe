--!strict
-- OWNER: ui thread. Makes ScreenGuis with a scaled "Root" frame, so every layout is written once
-- at the spec's 400 px phone-landscape reference and fits phones, tablets and PCs.
-- Scale = clamp(min(height / 400, width / 720), 0.85, 1.6). UIScale also scales strokes and corners.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Theme = require(script.Parent.Theme)

local Root = {}

function Root.ScaleFor(size: Vector2): number
	local s = Theme.Sizes
	if size.X <= 0 or size.Y <= 0 then
		return 1
	end
	return math.clamp(math.min(size.Y / s.RefHeight, size.X / s.RefWidth), s.MinScale, s.MaxScale)
end

-- True on phones and tablets (touch with no keyboard).
function Root.IsTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- Returns (gui, root). Parent children to root. fullScreen ignores the top bar and safe insets (for dims).
function Root.Screen(name: string, displayOrder: number, fullScreen: boolean?): (ScreenGui, Frame)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = displayOrder
	gui.IgnoreGuiInset = fullScreen == true
	gui.ScreenInsets = if fullScreen then Enum.ScreenInsets.None else Enum.ScreenInsets.CoreUISafeInsets

	local root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	local uiScale = Instance.new("UIScale")
	uiScale.Parent = root

	local function fit()
		local scale = Root.ScaleFor(gui.AbsoluteSize)
		uiScale.Scale = scale
		root.Size = UDim2.fromScale(1 / scale, 1 / scale)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	fit()
	return gui, root
end

-- Current UI scale of a root made by Root.Screen.
function Root.CurrentScale(root: Frame): number
	local s = root:FindFirstChildOfClass("UIScale")
	return if s then s.Scale else 1
end

return Root
