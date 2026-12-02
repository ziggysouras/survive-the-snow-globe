--!strict
-- OWNER: ui thread.
-- The always-on HUD (UI spec section 7), phone first:
--   top centre: phase pill (countdown + streak chip), satchel bar, pity chip. Nothing top-left.
--   left: coins + Shelf / Shop / Upgrades.  right: Gift, Advent, Auto-Sell.
--   HOLD! (132 px) up-left of the jump button, only near an active hold spot during Warning/Shake.
--   bottom centre: the Toy Shop SELL button and area UNLOCK button when you stand next to them.
-- Moments: SHAKE! countdown, SURVIVED!, TOSSED! (never with a shop offer), server banners, toasts.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local CycleState = require(ReplicatedStorage.Shared.CycleState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local UI = script.Parent.Parent:WaitForChild("UI")
local Theme = require(UI.Theme)
local UIFx = require(UI.UIFx)
local Root = require(UI.Root)
local C = require(UI.Components)
local Icons = require(UI.Icons)
local Announce = require(UI.Announce)
local Format = require(UI.Format)
local Sound = require(UI.Sound)
local Zones = require(UI.Zones)
local Passes = require(UI.Passes)

local DataController = require(script.Parent.DataController)
local ShelfController = require(script.Parent.ShelfController)
local ShopController = require(script.Parent.ShopController)

local HudController = {}

local state = {
	phase = nil :: string?,
	endsAt = 0,
	isMega = false,
	shakeIndex = 0,
	activeSpots = {} :: { BasePart },
	holding = nil :: BasePart?,
	nearSpot = nil :: BasePart?,
	giftWaiting = false,
	satchel = 0,
	streak = 0,
	pity = 0,
}

local ui: { [string]: any } = {}

local function event(name: string): RemoteEvent?
	-- Remotes added by other threads' PRs may not exist yet; skip them quietly until merged.
	if not (Remotes.Events :: any)[name] then
		return nil
	end
	return Remotes.Event(name)
end

local function fire(name: string, ...: any)
	local e = event(name)
	if e then
		e:FireServer(...)
	end
end

local function multiplier(streak: number): number
	return math.min(1 + streak * Config.Streak.StepMultiplier, Config.Streak.MaxMultiplier)
end

local function satchelCapacity(): number
	local upgrades = DataController.Get("Upgrades")
	local level = if upgrades then upgrades.Satchel or 1 else 1
	local levels = Config.Upgrades.Satchel.Levels
	local cap = levels[math.clamp(level, 1, #levels)]
	return if Passes.Owns("BigSatchel") then cap * 2 else cap
end

local function clock(seconds: number): string
	local s = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

------------------------------------------------------------------------
-- Build

local function buildTop(root: Frame)
	local top = Instance.new("Frame")
	top.Name = "Top"
	top.BackgroundTransparency = 1
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 8)
	top.Size = UDim2.fromOffset(300, 150)
	top.Parent = root

	-- Phase pill
	local pill, pillFace = C.Shaped(Theme.Buttons.Sky, UDim.new(0.3, 0), Theme.Sizes.Stroke, 6)
	pill.Name = "PhasePill"
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.fromScale(0.5, 0)
	pill.Size = UDim2.fromOffset(300, 60)
	Theme.Shine(pillFace)
	pill.Parent = top
	local icon = Icons.Make("Flake", 50)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.new(0, 8, 0.5, 0)
	icon.ZIndex = 5
	icon.Parent = pillFace
	ui.phaseIcon = icon
	ui.phaseFace = pillFace
	ui.phasePill = pill
	ui.phaseLabel = C.Label({
		Text = "GET READY",
		TextSize = Theme.Text.Countdown,
		Size = UDim2.new(1, -60, 0.8, 0),
		Position = UDim2.new(0, 38, 0.1, 0),
		Parent = pillFace,
	})

	-- Streak chip on the pill's right end (hidden at x1.0)
	local streak, streakLabel = C.Chip({
		Name = "Streak",
		Grad = Theme.Buttons.Berry,
		Text = "x1.0",
		TextSize = 20,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, 4, 0, 4),
		Size = UDim2.fromOffset(64, 30),
		Visible = false,
		Parent = pill,
	})
	streak.ZIndex = 6
	ui.streak = streak
	ui.streakLabel = streakLabel

	-- "MEGA NEXT!" tag under the pill
	local mega, megaLabel = C.Chip({
		Name = "MegaNext",
		Grad = Theme.Buttons.Warn,
		Text = "MEGA NEXT!",
		TextSize = 16,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, 2),
		Size = UDim2.fromOffset(120, 24),
		Visible = false,
		Parent = pill,
	})
	mega.ZIndex = 6
	ui.mega = mega
	ui.megaLabel = megaLabel

	-- Satchel bar
	ui.satchel = C.Bar({
		Name = "Satchel",
		Icon = "Flake",
		Text = "0/50",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 74),
		Size = UDim2.fromOffset(260, 34),
		Parent = top,
	})

	-- Pity chip
	local pity, pityLabel = C.Chip({
		Name = "Pity",
		Grad = Theme.Buttons.Grape,
		Icon = "Diamond",
		IconPad = 0.12,
		Text = "Diamond Ice+ in 40",
		TextSize = 18,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 116),
		Size = UDim2.fromOffset(220, 28),
		Parent = top,
	})
	ui.pity = pity
	ui.pityLabel = pityLabel
end

local function buildLeft(root: Frame)
	local col = Instance.new("Frame")
	col.Name = "Left"
	col.BackgroundTransparency = 1
	col.AnchorPoint = Vector2.new(0, 0.5)
	col.Position = UDim2.new(0, 12, 0.47, 0)
	col.Size = UDim2.fromOffset(180, 300)
	col.Parent = root
	C.List(col, Enum.FillDirection.Vertical, 14, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local coins, coinsLabel = C.Chip({
		Name = "Coins",
		Grad = Theme.Buttons.Track,
		Icon = "Coin",
		Text = "0",
		TextColor = Theme.Colors.Coin,
		Size = UDim2.fromOffset(160, 46),
		LayoutOrder = 1,
		Parent = col,
	})
	ui.coins = coins
	ui.setCoins = UIFx.Counter(coinsLabel, Format.Short, function()
		Sound.Play(Sound.Names.Coins)
		UIFx.Punch(coins, 1.15)
	end)

	local function side(
		name: string,
		kind: string,
		icon: string,
		caption: string,
		order: number,
		onClick: () -> ()
	)
		return C.Button({
			Name = name,
			Kind = kind,
			Icon = icon,
			IconOnly = true,
			Caption = caption,
			Radius = UDim.new(0, 18),
			Size = UDim2.fromOffset(68, 68),
			LayoutOrder = order,
			Parent = col,
			OnClick = onClick,
		})
	end
	ui.shelfButton = side("Shelf", "Sky", "Shelf", "Shelf", 2, function()
		ShelfController.Toggle()
	end)
	ui.shopButton = side("Shop", "Berry", "Shop", "Shop", 3, function()
		ShopController.Toggle("Robux")
	end)
	ui.upgradeButton = side("Upgrades", "Grape", "Upgrade", "Upgrade", 4, function()
		ShopController.Toggle("Upgrades")
	end)
end

local function buildRight(root: Frame)
	local col = Instance.new("Frame")
	col.Name = "Right"
	col.BackgroundTransparency = 1
	col.AnchorPoint = Vector2.new(1, 0.5)
	col.Position = UDim2.new(1, -12, 0.4, 0)
	col.Size = UDim2.fromOffset(90, 220)
	col.Parent = root
	C.List(
		col,
		Enum.FillDirection.Vertical,
		26,
		Enum.HorizontalAlignment.Right,
		Enum.VerticalAlignment.Center
	)

	ui.giftButton = C.Button({
		Name = "Gift",
		Kind = "Sun",
		Icon = "Gift",
		IconOnly = true,
		Caption = "OPEN!",
		Radius = UDim.new(0, 18),
		Size = UDim2.fromOffset(Theme.Sizes.SideButton, Theme.Sizes.SideButton),
		LayoutOrder = 1,
		Visible = false,
		Parent = col,
		OnClick = function()
			HudController.OpenGift()
		end,
	})
	ui.adventButton = C.Button({
		Name = "Advent",
		Kind = "Mint",
		Icon = "Advent",
		IconOnly = true,
		Caption = "Daily!",
		Radius = UDim.new(0, 18),
		Size = UDim2.fromOffset(Theme.Sizes.SideButton, Theme.Sizes.SideButton),
		LayoutOrder = 2,
		Visible = false,
		Parent = col,
		OnClick = function()
			fire(Remotes.Events.RequestClaimAdvent)
			ui.adventButton:Hide()
		end,
	})
	ui.autoSellButton = C.Button({
		Name = "AutoSell",
		Kind = "Mint",
		Icon = "Sell",
		IconOnly = true,
		Caption = "Sell",
		Radius = UDim.new(0, 18),
		Size = UDim2.fromOffset(Theme.Sizes.SideButton, Theme.Sizes.SideButton),
		LayoutOrder = 3,
		Visible = false,
		Parent = col,
		Sound = Sound.Names.Sell,
		OnClick = function()
			fire(Remotes.Events.RequestSell)
		end,
	})
end

local function placeHold()
	local hold = ui.hold.Root :: Frame
	if Root.IsTouch() then
		-- Up-left of the jump button with ~40 px clear (spec 7).
		hold.AnchorPoint = Vector2.new(0.5, 0.5)
		hold.Position = UDim2.new(1, -210, 1, -150)
	else
		hold.AnchorPoint = Vector2.new(0.5, 0.5)
		hold.Position = UDim2.new(0.5, 0, 1, -110)
	end
end

local function buildBottom(root: Frame)
	local size = Theme.Sizes.HoldButton
	ui.hold = C.Button({
		Name = "Hold",
		Kind = "Sun",
		Text = "HOLD!",
		TextSize = 34,
		Round = true,
		StrokeSize = 6,
		Size = UDim2.fromOffset(size, size),
		Visible = false,
		Parent = root,
		Sound = Sound.Names.Hold,
		OnClick = function()
			HudController.RequestHold()
		end,
	})
	-- Gold glow ring behind HOLD! (pulses with the button).
	local ring = Instance.new("Frame")
	ring.Name = "Glow"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(1.25, 1.25)
	ring.BackgroundColor3 = Theme.Buttons.Sun.Top
	ring.BackgroundTransparency = 0.55
	ring.ZIndex = -1
	Theme.Corner(ring, UDim.new(1, 0))
	ring.Parent = ui.hold.Root
	ui.holdKey = C.Label({
		Name = "Key",
		Text = "[E]",
		TextSize = 20,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 4),
		Size = UDim2.fromOffset(60, 24),
		Visible = not Root.IsTouch(),
		Parent = ui.hold.Root,
	})
	placeHold()

	-- Context action (Toy Shop SELL or area UNLOCK), bottom centre, clear of joystick and jump.
	ui.action = C.Button({
		Name = "Action",
		Kind = "Mint",
		Icon = "Sell",
		Text = "SELL",
		TextSize = 26,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(230, 64),
		Visible = false,
		Parent = root,
		OnClick = function()
			HudController.DoAction()
		end,
	})
	ui.actionKind = nil :: string?
end

------------------------------------------------------------------------
-- Refresh

local PHASE_LOOK: { [string]: { Grad: string, Icon: string, Text: string } } = {
	[CycleState.Collect] = { Grad = "Sky", Icon = "Flake", Text = "SHAKE IN" },
	[CycleState.Warning] = { Grad = "Warn", Icon = "Flake", Text = "SHAKE!" },
	[CycleState.Shake] = { Grad = "Warn", Icon = "Globe", Text = "HOLD ON!" },
	[CycleState.TreasureRain] = { Grad = "Sun", Icon = "Gift", Text = "GRAB IT!" },
}

local function setPhaseIcon(kind: string)
	local old = ui.phaseIcon :: GuiObject
	local icon = Icons.Make(kind, 50)
	icon.AnchorPoint = old.AnchorPoint
	icon.Position = old.Position
	icon.ZIndex = old.ZIndex
	icon.Parent = old.Parent
	old:Destroy()
	ui.phaseIcon = icon
	UIFx.Pop(icon)
end

local lastShownSecond = -1
local function refreshCountdown()
	local look = state.phase and PHASE_LOOK[state.phase]
	if not look then
		return
	end
	local left = state.endsAt - workspace:GetServerTimeNow()
	local secs = math.max(0, math.ceil(left))
	ui.phaseLabel.Text = `{look.Text} {clock(left)}`
	if secs ~= lastShownSecond then
		lastShownSecond = secs
		-- Last 3 seconds of a phase: punch 1.35 -> 1 with a rising tick.
		if secs <= 3 and secs > 0 and state.phase ~= CycleState.TreasureRain then
			UIFx.Punch(ui.phasePill, 1.12)
			Sound.Play(Sound.Names.Tick, 4 - secs)
		end
		if state.phase == CycleState.Warning and ui.shout then
			ui.shout.SetSub(tostring(secs))
			ui.shout.Punch()
		end
	end
end

local function refreshSatchel()
	local cap = satchelCapacity()
	local bar = ui.satchel
	local full = state.satchel >= cap
	bar:Set(state.satchel / math.max(cap, 1))
	if full then
		bar.Label.Text = "FULL! SELL"
		bar:SetGrad({ Top = Theme.Colors.SatchelFull, Bottom = Color3.fromHex("#E23B86") })
		if not ui.stopSatchelWobble then
			-- Wobble every 2 s while full (spec 7).
			local alive = true
			ui.stopSatchelWobble = function()
				alive = false
			end
			task.spawn(function()
				while alive do
					local stop = UIFx.Wobble(bar.Root, 4, 0.15)
					task.wait(0.45)
					stop()
					task.wait(1.55)
				end
			end)
			Announce.Toast("Satchel full! Sell at the Toy Shop", "Info", "Satchel")
		end
	else
		bar.Label.Text = `{Format.Commas(state.satchel)}/{Format.Commas(cap)}`
		bar:SetGrad({ Top = Theme.Colors.Flake, Bottom = Color3.fromHex("#2FA6E8") })
		if ui.stopSatchelWobble then
			ui.stopSatchelWobble()
			ui.stopSatchelWobble = nil
		end
	end
end

local function refreshStreak()
	local m = multiplier(state.streak)
	if m > 1.001 then
		ui.streakLabel.Text = string.format("x%.1f", m)
		if not ui.streak.Visible then
			UIFx.Pop(ui.streak)
		else
			UIFx.Punch(ui.streak)
		end
	else
		ui.streak.Visible = false
	end
end

local function refreshPity()
	local left = math.max(1, Config.Treasure.PityLimit - state.pity)
	ui.pityLabel.Text = `Diamond Ice+ in {left}`
	if left <= 5 then
		if not ui.stopPityPulse then
			ui.stopPityPulse = UIFx.Pulse(ui.pity, 1.1)
		end
	elseif ui.stopPityPulse then
		ui.stopPityPulse()
		ui.stopPityPulse = nil
	end
end

local function refreshMega()
	-- The next shake is a Mega Shake when the upcoming shake index lands on MegaEvery.
	local nextIndex = if state.phase == CycleState.Collect then state.shakeIndex + 1 else -1
	local show = nextIndex > 0 and nextIndex % Config.Cycle.MegaEvery == 0
	if show and not ui.mega.Visible then
		UIFx.Pop(ui.mega)
	elseif not show then
		ui.mega.Visible = false
	end
end

local function showGift(on: boolean)
	state.giftWaiting = on
	local b = ui.giftButton
	if on then
		if ui.stopGiftPulse then
			ui.stopGiftPulse()
		end
		b:Show()
		Sound.Play(Sound.Names.GiftReady)
		task.delay(0.36, function()
			if state.giftWaiting and not ui.stopGiftPulse then
				ui.stopGiftPulse = UIFx.Pulse(b.Root, 1.08)
				ui.stopGiftTwinkle = UIFx.Twinkle(b.Face, 3)
			end
		end)
	else
		if ui.stopGiftPulse then
			ui.stopGiftPulse()
			ui.stopGiftPulse = nil
		end
		if ui.stopGiftTwinkle then
			ui.stopGiftTwinkle()
			ui.stopGiftTwinkle = nil
		end
		b:Hide()
	end
end

local function todayKey(): string
	-- Roblox os.date only supports "*t" / "!*t"; DataSchema keys days as "2026-12-14" (UTC).
	local t = os.date("!*t", math.floor(workspace:GetServerTimeNow())) :: any
	return string.format("%04d-%02d-%02d", t.year, t.month, t.day)
end

local function refreshAdvent()
	local advent = DataController.Get("Advent")
	local now = os.date("!*t", math.floor(workspace:GetServerTimeNow())) :: any
	local season = now.month == 12 and now.day <= 25
	local claimed = advent and advent.Claimed and advent.Claimed[todayKey()]
	local show = advent ~= nil and season and not claimed
	if show then
		ui.adventButton:Show()
	else
		ui.adventButton:Hide()
	end
end

local function refreshAutoSell()
	if Passes.Owns("AutoSell") then
		ui.autoSellButton:Show()
	else
		ui.autoSellButton:Hide()
	end
end

-- HOLD! visibility: near an active spot during Warning or Shake.
local function refreshHold()
	-- Holds lock TossDelay seconds into the Shake (core thread), so stop offering HOLD! after that.
	local tossDelay = (Config.Toss :: any).TossDelay or 1.5
	local shakeOpen = state.phase == CycleState.Shake
		and workspace:GetServerTimeNow() < state.endsAt - Config.Cycle.Shake + tossDelay
	local character = Players.LocalPlayer.Character
	local tossing = character ~= nil and character:GetAttribute("Tossing") == true
	local inPhase = (state.phase == CycleState.Warning or shakeOpen) and not tossing
	local b = ui.hold
	if state.holding then
		b:SetKind("Mint")
		b:SetText("SAFE!")
		ui.holdKey.Visible = false
		if not b.Root.Visible then
			UIFx.Pop(b.Root)
		end
		if ui.stopHoldPulse then
			ui.stopHoldPulse()
			ui.stopHoldPulse = nil
		end
		return
	end
	b:SetKind("Sun")
	b:SetText("HOLD!")
	ui.holdKey.Visible = not Root.IsTouch()
	if inPhase and state.nearSpot then
		if not b.Root.Visible then
			UIFx.Pop(b.Root)
			task.delay(0.36, function()
				if b.Root.Visible and not ui.stopHoldPulse and not state.holding then
					ui.stopHoldPulse = UIFx.Pulse(b.Root, 1.08)
				end
			end)
		end
	else
		if ui.stopHoldPulse then
			ui.stopHoldPulse()
			ui.stopHoldPulse = nil
		end
		if b.Root.Visible then
			UIFx.Shrink(b.Root)
		end
	end
end

-- Bottom-centre context button: SELL in the Toy Shop, UNLOCK next to a locked gate.
local function refreshAction()
	local b = ui.action
	local kind: string? = nil
	local gate: Instance? = nil
	if Zones.IsInToyShop() and state.satchel > 0 then
		kind = "Sell"
	else
		gate = Zones.NearLockedGate(DataController.Get("Areas"), 14)
		if gate then
			kind = "Unlock"
		end
	end

	if kind == "Sell" then
		local coins =
			math.floor(state.satchel * Config.Snowflakes.CoinsPerSnowflake * multiplier(state.streak))
		b:SetKind("Mint")
		b:SetText(`SELL +{Format.Short(coins)}`)
	elseif kind == "Unlock" and gate then
		local areaId = gate:GetAttribute("AreaId")
		local price = 0
		for _, area in Config.Areas do
			if area.Id == areaId then
				price = area.Price
			end
		end
		ui.actionArea = areaId
		local coins = DataController.Get("Coins") or 0
		b:SetKind("Mint")
		b:SetText(`UNLOCK {Format.Short(price)}`)
		b:SetEnabled(coins >= price)
	end
	if kind ~= "Unlock" then
		b:SetEnabled(true)
	end

	if kind ~= ui.actionKind then
		ui.actionKind = kind
		if kind then
			UIFx.Pop(b.Root)
		elseif b.Root.Visible then
			UIFx.Shrink(b.Root)
		end
	end
end

------------------------------------------------------------------------
-- Actions

function HudController.RequestHold()
	if state.holding or not state.nearSpot then
		return
	end
	fire(Remotes.Events.RequestHold, state.nearSpot)
	UIFx.Punch(ui.hold.Root, 0.85)
end

function HudController.DoAction()
	if ui.actionKind == "Sell" then
		Sound.Play(Sound.Names.Sell)
		fire(Remotes.Events.RequestSell)
	elseif ui.actionKind == "Unlock" and ui.actionArea then
		fire(Remotes.Events.RequestUnlockArea, ui.actionArea)
	end
end

function HudController.OpenGift()
	if not state.giftWaiting then
		return
	end
	fire(Remotes.Events.RequestOpenGift)
	showGift(false)
end

-- The Shelf button bounces when a new ornament flies into it.
function HudController.BounceShelf()
	if ui.shelfButton then
		UIFx.Punch(ui.shelfButton.Root, 1.25)
	end
end

-- Where the Shelf button sits on screen (for the Gift reveal card to fly into).
function HudController.ShelfButtonPosition(): Vector2?
	if not ui.shelfButton then
		return nil
	end
	local face = ui.shelfButton.Face :: GuiObject
	return face.AbsolutePosition + face.AbsoluteSize / 2
end

------------------------------------------------------------------------
-- Cycle moments

local function onCycle(phase: string, endsAt: number, shakeIndex: number, isMega: boolean)
	local previous = state.phase
	state.phase = phase
	state.endsAt = endsAt
	state.shakeIndex = shakeIndex or state.shakeIndex
	state.isMega = isMega == true
	lastShownSecond = -1

	local look = PHASE_LOOK[phase]
	if look then
		Theme.Fill(ui.phaseFace, Theme.Buttons[look.Grad])
		setPhaseIcon(look.Icon)
		UIFx.Punch(ui.phasePill, 1.15)
	end

	if phase == CycleState.Warning then
		ui.shout = Announce.Shout(if state.isMega then "MEGA SHAKE!" else "SHAKE!", {
			Mega = state.isMega,
			Sub = tostring(math.max(0, math.ceil(endsAt - workspace:GetServerTimeNow()))),
		})
	elseif ui.shout then
		ui.shout.Hide()
		ui.shout = nil
	end

	if phase == CycleState.Shake and previous ~= nil then
		-- Centre stays clear during the shake; only HOLD!/SAFE! and the pill.
		C.CloseAllPanels()
	elseif phase == CycleState.TreasureRain then
		Announce.Moment("TREASURE RAIN!", { Grad = Theme.Buttons.Sun, Duration = 1.4 })
		if not (Remotes.Events :: any).GiftReady then
			-- Fallback until the GiftReady remote exists: every player gets a Gift each Treasure Rain.
			showGift(true)
		end
	elseif phase == CycleState.Collect then
		state.activeSpots = {}
		if state.giftWaiting then
			showGift(false)
		end
	end

	refreshMega()
	refreshHold()
	refreshCountdown()
end

local function onTossed(lost: number, savedByAngel: boolean)
	state.holding = nil
	-- Never sell anything here (UI spec / game rules): no offers on the toss screen.
	C.CloseAllPanels()
	if savedByAngel then
		Announce.Moment("SNOW ANGEL SAVED YOU!", { Grad = Theme.Buttons.Sky, Size = 56, Duration = 2 })
	else
		Announce.Moment("TOSSED!", {
			Grad = Theme.Buttons.Berry,
			Font = Theme.Fonts.Shout,
			Size = 90,
			Spin = true,
			Duration = 2,
		})
		if lost and lost > 0 then
			task.delay(2, function()
				Announce.FloatUp(`-{Format.Commas(lost)} snow`, Theme.Colors.Flake)
			end)
		end
	end
	refreshHold()
end

local function onSurvived(streak: number, mult: number)
	state.streak = streak
	Announce.Moment("SURVIVED!", {
		Grad = { Top = Theme.Colors.Safe, Bottom = Color3.fromHex("#22A64B") },
		Sub = string.format("Streak x%.1f", mult or multiplier(streak)),
		Duration = 1.2,
	})
	refreshStreak()
end

------------------------------------------------------------------------
-- Lifecycle

function HudController.Init()
	local gui, root = Root.Screen("Hud", 5)
	ui.gui = gui
	ui.root = root
	buildTop(root)
	buildLeft(root)
	buildRight(root)
	buildBottom(root)
	UserInputService.LastInputTypeChanged:Connect(placeHold)
	ShelfController.FlyTarget = HudController.ShelfButtonPosition
	ShelfController.OnFlyIn = HudController.BounceShelf
end

function HudController.Start()
	Passes.Start()
	Passes.OnChanged(function()
		refreshSatchel()
		refreshAutoSell()
	end)

	Remotes.Event(Remotes.Events.CycleChanged).OnClientEvent:Connect(onCycle)
	Remotes.Event(Remotes.Events.HoldSpotsChanged).OnClientEvent:Connect(function(spots)
		state.activeSpots = if typeof(spots) == "table" then spots else {}
	end)
	Remotes.Event(Remotes.Events.HoldChanged).OnClientEvent:Connect(function(spot)
		local was = state.holding
		state.holding = spot
		if spot and not was then
			UIFx.Punch(ui.hold.Root, 1.25)
		end
		refreshHold()
	end)
	Remotes.Event(Remotes.Events.Tossed).OnClientEvent:Connect(onTossed)
	Remotes.Event(Remotes.Events.ShakeSurvived).OnClientEvent:Connect(onSurvived)
	Remotes.Event(Remotes.Events.Banner).OnClientEvent:Connect(function(text, tierId)
		Announce.Banner(tostring(text), tierId)
	end)
	Remotes.Event(Remotes.Events.Notify).OnClientEvent:Connect(function(text, kind)
		Announce.Toast(tostring(text), kind)
	end)
	Remotes.Event(Remotes.Events.GiftOpened).OnClientEvent:Connect(function(_, _, _, _, pity)
		if typeof(pity) == "number" then
			state.pity = pity
			refreshPity()
		end
		showGift(false)
	end)
	local giftReady = event("GiftReady")
	if giftReady then
		giftReady.OnClientEvent:Connect(function()
			showGift(true)
		end)
	end

	DataController.OnChanged("Coins", function(v)
		ui.setCoins(v or 0)
	end)
	DataController.OnChanged("Pity", function(v)
		state.pity = v or 0
		refreshPity()
	end)
	DataController.OnChanged("Upgrades", refreshSatchel)
	DataController.OnChanged("Advent", refreshAdvent)
	DataController.OnChanged("Session.Satchel", function(v)
		state.satchel = v or 0
		refreshSatchel()
	end)
	DataController.OnChanged("Session.Streak", function(v)
		state.streak = v or 0
		refreshStreak()
	end)

	refreshSatchel()
	refreshPity()

	-- 10 Hz: countdown text, nearest active hold spot (distance to the spot's box, like the server), context button.
	local maxDist = Config.HoldSpots.MaxHoldDistance * 0.9
	while true do
		refreshCountdown()
		local pos = Zones.RootPosition()
		local near: BasePart? = nil
		if pos and #state.activeSpots > 0 then
			near = Zones.Nearest(state.activeSpots, pos, maxDist) :: BasePart?
		end
		if near ~= state.nearSpot or state.phase == CycleState.Shake then
			state.nearSpot = near
			refreshHold()
		end
		refreshAction()
		task.wait(0.1)
	end
end

-- Keyboard / gamepad: E or X = HOLD!, F or Y = Sell/Unlock, G = open Gift.
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.E or key == Enum.KeyCode.ButtonX then
		HudController.RequestHold()
	elseif key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonY then
		HudController.DoAction()
	elseif key == Enum.KeyCode.G then
		HudController.OpenGift()
	end
end)

return HudController
