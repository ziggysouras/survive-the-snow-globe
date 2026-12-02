--!strict
-- OWNER: ui thread. Shared UI helpers so every screen looks the same:
-- Fredoka One, thick Ink outline, rounded corners, soft gradient, press-squish tween.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)

local Theme = {}
Theme.Font = Config.Style.Font
Theme.Colors = Config.Style.Colors

function Theme.Corner(parent: GuiObject, scale: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale or 0.25, 0)
	c.Parent = parent
	return c
end

function Theme.Stroke(parent: GuiObject, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = Theme.Colors.Ink
	s.Thickness = thickness or 3
	s.ApplyStrokeMode = if parent:IsA("TextLabel") or parent:IsA("TextButton")
		then Enum.ApplyStrokeMode.Contextual
		else Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- Squish to 92% on press, spring back on release.
function Theme.PressSquish(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local down = TweenInfo.new(Config.Style.TweenFast, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local up = TweenInfo.new(Config.Style.TweenNormal, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, down, { Scale = 0.92 }):Play()
	end)
	local function release()
		TweenService:Create(scale, up, { Scale = 1 }):Play()
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
end

return Theme
