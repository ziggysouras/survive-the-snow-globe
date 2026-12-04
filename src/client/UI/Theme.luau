--!strict
-- OWNER: ui thread. Every UI token from the UI spec (/mnt/project-files/ui-spec/Snow Globe UI Spec v1.md):
-- bright toy-box Christmas, chunky glossy, thick Ink outlines. Gameplay numbers stay in Shared.Config;
-- this file only holds UI style and layout values.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage.Shared.Config)
local Rarity = require(ReplicatedStorage.Shared.Rarity)

local Theme = {}

local function hex(h: string): Color3
	return Color3.fromHex(h)
end

-- Fonts (spec 3)
Theme.Font = Config.Style.Font
Theme.Fonts = table.freeze({
	Main = Font.fromEnum(Enum.Font.FredokaOne),
	Shout = Font.fromEnum(Enum.Font.LuckiestGuy), -- SHAKE! / MEGA SHAKE! / TOSSED! only
	Body = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.Bold),
})

-- Core colours (spec 2)
Theme.Colors = table.freeze({
	Ink = hex("#151B36"),
	Snow = hex("#FFFFFF"),
	White = hex("#FFFFFF"),
	Frost = hex("#F2F9FF"),
	FrostDeep = hex("#CFE6FF"),
	InnerLine = hex("#8FB8E0"),
	DimColor = hex("#0B1030"),
	Coin = hex("#FFC93C"),
	Flake = hex("#7FDBFF"),
	SatchelFull = hex("#FF5FA2"),
	Safe = hex("#4CE07A"),
	PriceBad = hex("#FF4D5E"),
	Track = hex("#2A3566"),
	-- Kept for older callers that used Config.Style names.
	Sky = hex("#5CC2FF"),
	Gold = hex("#FFC93C"),
	Candy = hex("#FF7DB8"),
	Pine = hex("#6BE58A"),
})
Theme.ShadeTransparency = 0.45
Theme.DimTransparency = 0.45

export type Grad = { Top: Color3, Bottom: Color3 }

-- Button gradients, top -> bottom (spec 2). Rarity colours are never used on buttons.
Theme.Buttons = table.freeze({
	Sky = { Top = hex("#5CC2FF"), Bottom = hex("#1F7FE0") },
	Mint = { Top = hex("#6BE58A"), Bottom = hex("#22A64B") },
	Berry = { Top = hex("#FF7DB8"), Bottom = hex("#E23B86") },
	Grape = { Top = hex("#A98BFF"), Bottom = hex("#6A4EE0") },
	Sun = { Top = hex("#FFE066"), Bottom = hex("#FFAA1F") },
	Close = { Top = hex("#FF6B76"), Bottom = hex("#D9303F") },
	Disabled = { Top = hex("#C9D3E0"), Bottom = hex("#9AA8BB") },
	Warn = { Top = hex("#FF4FA0"), Bottom = hex("#B23BFF") },
	Frost = { Top = hex("#F2F9FF"), Bottom = hex("#CFE6FF") },
	White = { Top = hex("#FFFFFF"), Bottom = hex("#E6F1FC") },
	Track = { Top = hex("#202A55"), Bottom = hex("#34407A") },
} :: { [string]: Grad })

-- Rarity card looks (spec 8). Seq overrides Top/Bottom for multi-colour tiers.
Theme.Rarity = table.freeze({
	Frosty = { Main = hex("#DDEFFF"), Top = hex("#FFFFFF"), Bottom = hex("#BFDDF7") },
	Sparkly = { Main = hex("#5BE37D"), Top = hex("#8DF5A6"), Bottom = hex("#2DBE58") },
	Glacier = { Main = hex("#3A9BFF"), Top = hex("#7CC4FF"), Bottom = hex("#1F6FE0") },
	DiamondIce = { Main = hex("#A66BFF"), Top = hex("#C9A4FF"), Bottom = hex("#7B3FE6") },
	Aurora = {
		Main = hex("#3BF5C8"),
		Top = hex("#3BF5C8"),
		Bottom = hex("#C66BFF"),
		Seq = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("#3BF5C8")),
			ColorSequenceKeypoint.new(0.33, hex("#5B8CFF")),
			ColorSequenceKeypoint.new(0.66, hex("#C66BFF")),
			ColorSequenceKeypoint.new(1, hex("#FF7AD9")),
		}),
		Animated = true,
	},
	Cosmic = { Main = hex("#2A1B66"), Top = hex("#3E2A8C"), Bottom = hex("#120B3A"), Rainbow = true },
	Secret = {
		Main = hex("#FFD54A"),
		Top = hex("#FFD54A"),
		Bottom = hex("#FF7AD9"),
		Seq = ColorSequence.new({
			ColorSequenceKeypoint.new(0, hex("#FF6B76")),
			ColorSequenceKeypoint.new(0.2, hex("#FFE066")),
			ColorSequenceKeypoint.new(0.4, hex("#6BE58A")),
			ColorSequenceKeypoint.new(0.6, hex("#5CC2FF")),
			ColorSequenceKeypoint.new(0.8, hex("#A98BFF")),
			ColorSequenceKeypoint.new(1, hex("#FF7DB8")),
		}),
		Animated = true,
		Rainbow = true,
	},
} :: { [string]: any })

Theme.RainbowSeq = Theme.Rarity.Secret.Seq

-- Layout (spec 4): offsets at a phone-landscape reference height of 400 px; Root scales to the screen.
Theme.Sizes = table.freeze({
	RefHeight = 400,
	RefWidth = 720, -- narrow phones (iPhone SE) shrink a little so nothing overlaps
	MinScale = 0.85,
	MaxScale = 1.6,
	Stroke = 4, -- every outline
	PanelStroke = 5,
	TextStroke = 2.5,
	TitleStroke = 3.5,
	Shadow = 6, -- drop shadow offset under buttons
	PanelShadow = 8,
	SideButton = 84,
	HoldButton = 132,
	Pill = Vector2.new(200, 64),
	SmallPill = Vector2.new(140, 52),
	Close = 56,
})

-- Text sizes at scale 1 (spec 3)
Theme.Text = table.freeze({
	Countdown = 40,
	Title = 34,
	Button = 26,
	Hud = 24,
	Card = 18,
	Body = 15,
	Small = 16,
})

-- Tweens (spec 12)
Theme.Tween = table.freeze({
	PressIn = TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	PressOut = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	Hover = TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Fast = TweenInfo.new(Config.Style.TweenFast, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Normal = TweenInfo.new(Config.Style.TweenNormal, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Pop = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	PanelIn = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	PanelOut = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
	Dim = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Punch = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	ToastIn = TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	ToastOut = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
	Count = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Pulse = TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
	Bob = TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
})

function Theme.Tier(tierId: string?): any
	return (tierId and Theme.Rarity[tierId]) or Theme.Rarity.Frosty
end

function Theme.TierColor(tierId: string?): Color3
	return Theme.Tier(tierId).Main
end

function Theme.TierName(tierId: string?): string
	local tier = tierId and (Rarity.ById :: any)[tierId]
	return if tier then tier.Name else "???"
end

function Theme.TierRank(tierId: string?): number
	local tier = tierId and (Rarity.ById :: any)[tierId]
	return if tier then tier.Rank else 0
end

function Theme.Corner(parent: GuiObject, radius: UDim?): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius or UDim.new(0, 14)
	c.Parent = parent
	return c
end

function Theme.Stroke(parent: GuiObject, thickness: number?, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.Colors.Ink
	s.Thickness = thickness or Theme.Sizes.Stroke
	s.LineJoinMode = Enum.LineJoinMode.Round
	s.ApplyStrokeMode = if parent:IsA("TextLabel")
			or parent:IsA("TextButton")
			or parent:IsA("TextBox")
		then Enum.ApplyStrokeMode.Contextual
		else Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- Mix a colour toward black (Darken) or white (Lighten) by amount 0..1.
function Theme.Darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), math.clamp(amount, 0, 1))
end

function Theme.Lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), math.clamp(amount, 0, 1))
end

-- Vertical top -> bottom gradient. The object's BackgroundColor3 must be white (Theme.Fill does this).
function Theme.Gradient(parent: GuiObject, top: Color3, bottom: Color3): UIGradient
	local g = parent:FindFirstChild("Fill") :: UIGradient?
	if not g then
		g = Instance.new("UIGradient")
		assert(g, "UIGradient was not created")
		g.Name = "Fill"
		g.Rotation = 90
		g.Parent = parent
	end
	assert(g, "Fill gradient missing")
	g.Color = ColorSequence.new(top, bottom)
	return g
end

function Theme.Fill(parent: GuiObject, grad: Grad): UIGradient
	parent.BackgroundColor3 = Color3.new(1, 1, 1)
	parent.BackgroundTransparency = 0
	return Theme.Gradient(parent, grad.Top, grad.Bottom)
end

-- White glassy highlight across the top of a glossy shape (spec 5).
function Theme.Shine(parent: GuiObject, round: boolean?): Frame
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.55
	shine.BorderSizePixel = 0
	if round then
		shine.AnchorPoint = Vector2.new(0.5, 0)
		shine.Position = UDim2.new(0.5, 0, 0.08, 0)
		shine.Size = UDim2.fromScale(0.6, 0.34)
	else
		shine.Position = UDim2.fromOffset(7, 5)
		shine.Size = UDim2.new(1, -14, 0.4, 0)
	end
	shine.ZIndex = 2
	Theme.Corner(shine, UDim.new(if round then 1 else 0.5, 0))
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new(0.4, 1)
	fade.Parent = shine
	shine.Parent = parent
	return shine
end

-- Older helper kept for compatibility: squish to 92% on press, spring back on release.
function Theme.PressSquish(button: GuiButton)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, Theme.Tween.PressIn, { Scale = 0.92 }):Play()
	end)
	local function release()
		TweenService:Create(scale, Theme.Tween.PressOut, { Scale = 1 }):Play()
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
end

return Theme
