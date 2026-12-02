--!strict
-- OWNER: ui thread. Everything that shouts at the player:
--   Shout   giant centre word (SHAKE! / MEGA SHAKE!), Luckiest Guy, wobbling
--   Moment  quick centre-top word (SURVIVED!, TOSSED!, TREASURE RAIN!)
--   Toast   small pill under the HUD (shop results, satchel full, upgrade bought)
--   Banner  rarity banners, queued; rarer skips the queue (spec 8)
-- Never shows a shop offer. Sounds go through UI/Sound hooks.

local Players = game:GetService("Players")
local Theme = require(script.Parent.Theme)
local UIFx = require(script.Parent.UIFx)
local Root = require(script.Parent.Root)
local Sound = require(script.Parent.Sound)
local C = require(script.Parent.Components)

local Announce = {}

local gui: ScreenGui
local root: Frame
local fullRoot: Frame
local stack: Frame -- banner slot + toasts, under the pity chip
local toastHolder: Frame
local bannerSlot: Frame

local function ensure()
	if gui then
		return
	end
	gui, root = Root.Screen("Announce", 20)
	local _full
	_full, fullRoot = Root.Screen("AnnounceFull", 40, true)

	stack = Instance.new("Frame")
	stack.Name = "Stack"
	stack.BackgroundTransparency = 1
	stack.AnchorPoint = Vector2.new(0.5, 0)
	stack.Position = UDim2.new(0.5, 0, 0, 150)
	stack.Size = UDim2.fromOffset(620, 260)
	stack.Parent = root
	C.List(stack, Enum.FillDirection.Vertical, 8)

	bannerSlot = Instance.new("Frame")
	bannerSlot.Name = "BannerSlot"
	bannerSlot.BackgroundTransparency = 1
	bannerSlot.Size = UDim2.fromOffset(620, 100)
	bannerSlot.Visible = false
	bannerSlot.LayoutOrder = 1
	bannerSlot.Parent = stack

	toastHolder = Instance.new("Frame")
	toastHolder.Name = "Toasts"
	toastHolder.BackgroundTransparency = 1
	toastHolder.Size = UDim2.fromOffset(320, 130)
	toastHolder.LayoutOrder = 2
	toastHolder.Parent = stack
	C.List(toastHolder, Enum.FillDirection.Vertical, 6)
end

local function shoutLabel(
	parent: Instance,
	text: string,
	size: number,
	grad: Theme.Grad,
	font: Font?
): TextLabel
	local l = C.Label({
		Text = text,
		Font = font or Theme.Fonts.Shout,
		TextSize = size,
		Stroke = 8,
		Size = UDim2.fromScale(1, 1),
		Parent = parent,
	})
	l.TextColor3 = Color3.new(1, 1, 1)
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(grad.Top, grad.Bottom)
	g.Parent = l
	return l
end

------------------------------------------------------------------------
-- Shout

export type ShoutHandle = { SetSub: (string) -> (), Punch: () -> (), Hide: () -> () }

local currentShout: ShoutHandle? = nil

-- opts: Sub (string), Grad (Theme.Grad, default Warn), Mega (1.3x bigger)
function Announce.Shout(text: string, opts: { [string]: any }?): ShoutHandle
	ensure()
	local o = opts or {}
	if currentShout then
		currentShout.Hide()
	end
	local scale = if o.Mega then 1.3 else 1
	local holder = Instance.new("Frame")
	holder.Name = "Shout"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.42)
	holder.Size = UDim2.fromOffset(700 * scale, 120 * scale)
	holder.Parent = root
	local word = shoutLabel(holder, text, 110 * scale, o.Grad or Theme.Buttons.Warn)

	local sub = C.Label({
		Name = "Sub",
		Text = o.Sub or "",
		TextSize = 44,
		Stroke = 4,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 52),
		Parent = holder,
	})
	sub.Visible = o.Sub ~= nil

	UIFx.Pop(holder, Theme.Tween.Pop)
	local stopWobble = UIFx.Wobble(word, 6, 0.6)
	Sound.Play(Sound.Names.Shout, text)

	local hidden = false
	local handle: ShoutHandle
	handle = {
		SetSub = function(t: string)
			sub.Text = t
			sub.Visible = true
			UIFx.Punch(sub, 1.35)
		end,
		Punch = function()
			UIFx.Punch(word, 1.2)
		end,
		Hide = function()
			if hidden then
				return
			end
			hidden = true
			stopWobble()
			if currentShout == handle then
				currentShout = nil
			end
			UIFx.Shrink(holder, true)
		end,
	}
	currentShout = handle
	return handle
end

function Announce.HideShout()
	if currentShout then
		currentShout.Hide()
	end
end

------------------------------------------------------------------------
-- Moment: quick word at centre-top that pops and leaves by itself.

-- opts: Sub, Grad, Font, Size (default 72), Duration (default 1.2), Spin (spins in 15 degrees)
function Announce.Moment(text: string, opts: { [string]: any }?)
	ensure()
	local o = opts or {}
	local size = o.Size or 72
	local holder = Instance.new("Frame")
	holder.Name = "Moment"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.34)
	holder.Size = UDim2.fromOffset(size * 8, size * 1.15)
	holder.Parent = root
	local word = shoutLabel(holder, text, size, o.Grad or Theme.Buttons.Mint, o.Font or Theme.Fonts.Main)
	if o.Sub then
		C.Label({
			Text = o.Sub,
			TextSize = 30,
			Stroke = 3,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 0),
			Size = UDim2.new(1, 0, 0, 36),
			Parent = holder,
		})
	end
	if o.Spin then
		word.Rotation = -15
		UIFx.Tween(word, Theme.Tween.Pop, { Rotation = 0 })
	end
	UIFx.Pop(holder)
	task.delay(o.Duration or 1.2, function()
		if holder.Parent then
			UIFx.Shrink(holder, true)
		end
	end)
end

-- Text that floats up and fades (e.g. "-18" snowflakes after a toss).
function Announce.FloatUp(text: string, color: Color3?)
	ensure()
	local l = C.Label({
		Text = text,
		TextSize = 40,
		Stroke = 3.5,
		Color = color or Theme.Colors.Flake,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(300, 48),
		Parent = root,
	})
	UIFx.Pop(l)
	local stroke = l:FindFirstChildOfClass("UIStroke")
	local t = UIFx.Tween(
		l,
		TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.fromScale(0.5, 0.38), TextTransparency = 1 }
	)
	if stroke then
		UIFx.Tween(stroke, TweenInfo.new(1.2), { Transparency = 1 })
	end
	t.Completed:Connect(function()
		l:Destroy()
	end)
end

------------------------------------------------------------------------
-- Toasts (spec 9): 300x56 pill, Back Out in, 2.5 s hold, max 2, newest on top.

local KIND_GRAD: { [string]: Theme.Grad } = {
	Info = Theme.Buttons.Sky,
	Success = Theme.Buttons.Mint,
	Error = Theme.Buttons.Berry,
}
local toastOrder = 0

-- kind: "Info" | "Success" | "Error", or a tier id for personal rarity toasts. icon: Icons kind.
function Announce.Toast(text: string, kind: string?, icon: string?)
	ensure()
	local grad = KIND_GRAD[kind or "Info"]
	if not grad and kind and Theme.Rarity[kind] then
		local r = Theme.Rarity[kind]
		grad = { Top = r.Top, Bottom = r.Bottom }
	end
	grad = grad or Theme.Buttons.Sky
	toastOrder -= 1
	local holder, label = C.Chip({
		Name = "Toast",
		Grad = grad,
		Icon = icon,
		IconPad = 0.16,
		Text = text,
		TextSize = 22,
		Size = UDim2.fromOffset(300, 56),
		LayoutOrder = toastOrder,
		Parent = toastHolder,
	})
	if kind == "Frosty" then
		-- Light card: keep text readable.
		label.TextColor3 = Theme.Colors.Snow
	end
	UIFx.Pop(holder, Theme.Tween.ToastIn)
	Sound.Play(Sound.Names.Toast, kind)

	-- Keep at most 2 on screen.
	local toasts = {}
	for _, child in toastHolder:GetChildren() do
		if child:IsA("Frame") and child.Name == "Toast" then
			table.insert(toasts, child)
		end
	end
	table.sort(toasts, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 3, #toasts do
		toasts[i]:Destroy()
	end

	task.delay(2.5, function()
		if holder.Parent then
			UIFx.Shrink(holder, true)
		end
	end)
end

------------------------------------------------------------------------
-- Rarity banners (spec 8). Server banners queue; higher rarity jumps ahead.

type BannerJob = { Text: string, TierId: string?, Rank: number }
local queue: { BannerJob } = {}
local showing = false

local BANNER_SIZE: { [number]: Vector2 } = {
	[4] = Vector2.new(520, 84), -- Diamond Ice
	[5] = Vector2.new(600, 100), -- Aurora
}

local function ribbon(job: BannerJob): (Frame, () -> ())
	local tier = Theme.Tier(job.TierId)
	local size = BANNER_SIZE[job.Rank] or Vector2.new(520, 84)
	local holder, face =
		C.Shaped({ Top = tier.Top, Bottom = tier.Bottom }, UDim.new(0.3, 0), Theme.Sizes.Stroke, 6)
	holder.Name = "Banner"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.fromScale(0.5, 0)
	holder.Size = UDim2.fromOffset(size.X, size.Y)
	Theme.Shine(face)
	local stops: { () -> () } = {}
	local fill = face:FindFirstChild("Fill") :: UIGradient
	if tier.Seq then
		fill.Color = tier.Seq
		fill.Rotation = 0
		table.insert(stops, UIFx.Slide(fill, 2.5, holder))
	end
	-- Folded ribbon tails behind the ends.
	for _, side in { -1, 1 } do
		local tail = Instance.new("Frame")
		tail.Name = "Tail"
		tail.AnchorPoint = Vector2.new(0.5, 0.5)
		tail.Position = UDim2.new(if side < 0 then 0 else 1, side * 14, 0.6, 0)
		tail.Size = UDim2.new(0, 46, 0.7, 0)
		tail.Rotation = side * 8
		tail.BackgroundColor3 = Theme.Darken(tier.Bottom, 0.25)
		tail.ZIndex = 0
		Theme.Corner(tail, UDim.new(0.25, 0))
		Theme.Stroke(tail, Theme.Sizes.Stroke)
		tail.Parent = holder
	end
	C.Label({
		Text = job.Text,
		Rich = true,
		TextSize = if job.Rank >= 5 then 34 else 30,
		Stroke = 3,
		Size = UDim2.fromScale(0.9, 0.7),
		Position = UDim2.fromScale(0.05, 0.15),
		Parent = face,
	})
	local stopTwinkle = UIFx.Twinkle(face, 3)
	table.insert(stops, stopTwinkle)
	return holder, function()
		for _, s in stops do
			s()
		end
	end
end

-- Cosmic: full-width ribbon at 30% height with a spinning rainbow outline.
local function cosmicRibbon(job: BannerJob): (Frame, () -> ())
	local tier = Theme.Tier(job.TierId)
	local holder, face = C.Shaped({ Top = tier.Top, Bottom = tier.Bottom }, UDim.new(0, 0), 6, 8)
	holder.Name = "CosmicRibbon"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.3)
	holder.Size = UDim2.new(1, 40, 0, 120)
	local stroke = face:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = Color3.new(1, 1, 1)
	local rainbow = Instance.new("UIGradient")
	rainbow.Color = Theme.RainbowSeq
	rainbow.Parent = stroke
	local stops = { UIFx.Spin(rainbow, 3, holder), UIFx.Twinkle(face, 3) }
	C.Label({
		Text = job.Text,
		Rich = true,
		TextSize = 46,
		Stroke = 4,
		Size = UDim2.fromScale(0.8, 0.6),
		Position = UDim2.fromScale(0.1, 0.2),
		Parent = face,
	})
	return holder, function()
		for _, s in stops do
			s()
		end
	end
end

-- Globe-ception: full-screen takeover.
local function takeover(job: BannerJob): (Frame, () -> ())
	local holder = Instance.new("Frame")
	holder.Name = "Takeover"
	holder.BackgroundColor3 = Theme.Colors.DimColor
	holder.BackgroundTransparency = 0.35
	holder.Size = UDim2.fromScale(1, 1)
	local word = shoutLabel(holder, job.Text, 80, Theme.Buttons.Sun, Theme.Fonts.Main)
	word.Size = UDim2.fromScale(0.8, 0.3)
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Position = UDim2.fromScale(0.5, 0.45)
	word.RichText = true
	local g = word:FindFirstChildOfClass("UIGradient") :: UIGradient
	g.Color = Theme.RainbowSeq
	g.Rotation = 0
	local stops = { UIFx.Slide(g, 2.5, holder), UIFx.Wobble(word, 4, 0.8) }
	return holder, function()
		for _, s in stops do
			s()
		end
	end
end

local function runQueue()
	if showing then
		return
	end
	showing = true
	task.spawn(function()
		while #queue > 0 do
			table.sort(queue, function(a, b)
				return a.Rank > b.Rank
			end)
			local job = table.remove(queue, 1) :: BannerJob
			local frame, stop
			local duration = 4
			if job.Rank >= 7 then
				frame, stop = takeover(job)
				frame.Parent = fullRoot
				duration = 4
			elseif job.Rank >= 6 then
				frame, stop = cosmicRibbon(job)
				frame.Parent = root
				duration = 6
			else
				frame, stop = ribbon(job)
				bannerSlot.Visible = true
				frame.Parent = bannerSlot
				duration = if job.Rank >= 5 then 5 else 4
			end
			UIFx.Pop(frame, Theme.Tween.Pop)
			Sound.Play(Sound.Names.Banner, job.TierId)
			task.wait(duration)
			UIFx.Shrink(frame, true)
			task.wait(0.2)
			stop()
			bannerSlot.Visible = false
		end
		showing = false
	end)
end

-- Server-wide rarity banner. text may use RichText (<b>Name</b>). tierId picks the look.
function Announce.Banner(text: string, tierId: string?)
	ensure()
	local rank = Theme.TierRank(tierId)
	if rank < 4 and tierId ~= nil then
		-- Common finds never get a server banner; show a personal toast instead.
		Announce.Toast(text, tierId)
		return
	end
	table.insert(queue, { Text = text, TierId = tierId, Rank = math.max(rank, 4) })
	runQueue()
end

function Announce.LocalPlayerName(): string
	return Players.LocalPlayer.DisplayName
end

return Announce
