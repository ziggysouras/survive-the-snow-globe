--!strict
-- OWNER: ui thread. Rarity cards for ornaments (UI spec 8 and 10): rarity gradient frame, white well,
-- a glossy ornament ball (placeholder until ViewportFrame renders of the real models), name, count chip.
-- Not found: dark silhouette with "?" and a faded rarity frame so kids know what they're hunting.

local Theme = require(script.Parent.Theme)
local UIFx = require(script.Parent.UIFx)
local C = require(script.Parent.Components)

local OrnamentCard = {}

local GRAY = Color3.fromHex("#9AA8BB")

-- A Christmas ornament ball: glossy circle + gold cap + hook loop.
function OrnamentCard.Ball(parent: Instance, tierId: string, found: boolean, size: UDim2): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Ball"
	holder.BackgroundTransparency = 1
	holder.Size = size
	holder.ZIndex = 3
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.Parent = holder

	local tier = Theme.Tier(tierId)
	local ball = Instance.new("Frame")
	ball.Name = "Glass"
	ball.AnchorPoint = Vector2.new(0.5, 1)
	ball.Position = UDim2.fromScale(0.5, 1)
	ball.Size = UDim2.fromScale(0.86, 0.86)
	ball.ZIndex = 3
	Theme.Corner(ball, UDim.new(1, 0))
	Theme.Stroke(ball, 3)
	if found then
		Theme.Fill(ball, { Top = Theme.Lighten(tier.Top, 0.1), Bottom = tier.Bottom })
		if tier.Seq then
			(ball:FindFirstChild("Fill") :: UIGradient).Color = tier.Seq
		end
		Theme.Shine(ball, true)
	else
		ball.BackgroundColor3 = Theme.Colors.Ink
		ball.BackgroundTransparency = 0.2
		C.Label({
			Text = "?",
			TextSize = 60,
			Stroke = 2.5,
			Color = Theme.Lighten(tier.Main, 0.3),
			Size = UDim2.fromScale(0.7, 0.7),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Parent = ball,
		})
	end
	ball.Parent = holder

	local cap = Instance.new("Frame")
	cap.Name = "Cap"
	cap.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.Position = UDim2.fromScale(0.5, 0.15)
	cap.Size = UDim2.fromScale(0.3, 0.14)
	cap.ZIndex = 4
	if found then
		Theme.Fill(cap, Theme.Buttons.Sun)
	else
		cap.BackgroundColor3 = Theme.Colors.Ink
	end
	Theme.Corner(cap, UDim.new(0.3, 0))
	Theme.Stroke(cap, 2.5)
	cap.Parent = holder

	local loop = Instance.new("Frame")
	loop.Name = "Loop"
	loop.AnchorPoint = Vector2.new(0.5, 0.5)
	loop.Position = UDim2.fromScale(0.5, 0.05)
	loop.Size = UDim2.fromScale(0.14, 0.12)
	loop.BackgroundTransparency = 1
	loop.ZIndex = 4
	Theme.Corner(loop, UDim.new(1, 0))
	Theme.Stroke(loop, 2.5)
	loop.Parent = holder

	holder.Parent = parent
	return holder
end

export type CardProps = {
	Ornament: { Id: string, Name: string, Tier: string },
	Count: number,
	Size: UDim2,
	Wide: boolean?, -- the Secret slot (wide, rainbow stroke)
	OnClick: (() -> ())?,
	Parent: Instance?,
	LayoutOrder: number?,
}

-- Returns (card, stop). Call stop() when the card is removed to end its animation loops.
function OrnamentCard.Make(p: CardProps): (Frame, () -> ())
	local o = p.Ornament
	local found = p.Count > 0
	local tier = Theme.Tier(o.Tier)
	local top, bottom = tier.Top, tier.Bottom
	if not found then
		top, bottom = top:Lerp(GRAY, 0.6), bottom:Lerp(GRAY, 0.6)
	end
	local holder, face = C.Shaped({ Top = top, Bottom = bottom }, UDim.new(0, 14), 3, 4)
	holder.Name = o.Id
	holder.Size = p.Size
	holder.LayoutOrder = p.LayoutOrder or 0
	local stops: { () -> () } = {}

	local fill = face:FindFirstChild("Fill") :: UIGradient
	if found and tier.Seq then
		fill.Color = tier.Seq
		if tier.Animated then
			table.insert(stops, UIFx.Slide(fill, 2.5, holder))
		end
	end
	if tier.Rainbow then
		local stroke = face:FindFirstChildOfClass("UIStroke") :: UIStroke
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Thickness = 4
		local rainbow = Instance.new("UIGradient")
		rainbow.Color = Theme.RainbowSeq
		rainbow.Parent = stroke
		if found then
			table.insert(stops, UIFx.Spin(rainbow, 3, holder))
		end
	end
	if o.Tier == "DiamondIce" and found then
		-- Inner white 2 px line (spec 8).
		local inner = Instance.new("Frame")
		inner.Name = "InnerLine"
		inner.BackgroundTransparency = 1
		inner.Size = UDim2.new(1, -6, 1, -6)
		inner.Position = UDim2.fromOffset(3, 3)
		inner.ZIndex = 2
		Theme.Corner(inner, UDim.new(0, 12))
		Theme.Stroke(inner, 2, Color3.new(1, 1, 1))
		inner.Parent = face
	end

	-- White well with the ball
	local well = Instance.new("Frame")
	well.Name = "Well"
	well.BackgroundColor3 = Color3.new(1, 1, 1)
	well.BackgroundTransparency = if found then 0.15 else 0.5
	well.ZIndex = 2
	Theme.Corner(well, UDim.new(0, 10))
	if p.Wide then
		well.Size = UDim2.new(0, 0, 0, 0)
		well.Visible = false
		OrnamentCard.Ball(face, o.Tier, found, UDim2.new(0.8, 0, 0.8, 0)).Position =
			UDim2.fromScale(0.04, 0.1)
	else
		well.AnchorPoint = Vector2.new(0.5, 0)
		well.Position = UDim2.new(0.5, 0, 0, 6)
		well.Size = UDim2.new(1, -12, 0.66, -6)
		local ball = OrnamentCard.Ball(well, o.Tier, found, UDim2.fromScale(0.82, 0.82))
		ball.AnchorPoint = Vector2.new(0.5, 0.5)
		ball.Position = UDim2.fromScale(0.5, 0.52)
	end
	well.Parent = face

	local nameText = if found then o.Name elseif p.Wide then "??? Secret ???" else "???"
	C.Label({
		Name = "OrnamentName",
		Text = nameText,
		TextSize = Theme.Text.Card,
		Wrap = true,
		Size = if p.Wide then UDim2.fromScale(0.62, 0.7) else UDim2.new(1, -8, 0.3, -4),
		Position = if p.Wide then UDim2.fromScale(0.3, 0.15) else UDim2.new(0, 4, 0.68, 0),
		Parent = face,
	})

	if p.Count > 1 then
		local chip = C.Chip({
			Name = "Count",
			Grad = Theme.Buttons.Track,
			Text = `x{p.Count}`,
			TextSize = 16,
			Shine = false,
			StrokeSize = 2.5,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -8, 0, 8),
			Size = UDim2.fromOffset(40, 24),
			Parent = holder,
		})
		chip.ZIndex = 5
	end

	if found and Theme.TierRank(o.Tier) >= 2 then
		table.insert(stops, UIFx.Twinkle(face, if Theme.TierRank(o.Tier) >= 4 then 3 else 2))
	end

	if p.OnClick then
		local hit = Instance.new("TextButton")
		hit.Name = "Hit"
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 8
		hit.Parent = face
		local onClick = p.OnClick
		hit.Activated:Connect(function()
			UIFx.Punch(holder, 0.92)
			onClick()
		end)
	end

	holder.Parent = p.Parent
	return holder, function()
		for _, s in stops do
			s()
		end
	end
end

return OrnamentCard
