--!strict
-- OWNER: ui thread.
-- Treasure Shelf panel (UI spec 10): Golden Globe progress (x / 21), one tab per area, 4 x 2 grid
-- (7 main ornaments + the area's Cosmic), and the wide Secret slot under every grid.
-- Gift reveal (spec 8): an instant card pop, gentle bob, then it flies into the Shelf button.
-- No spinning, no scrolling strips, no fake-outs.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ornaments = require(ReplicatedStorage.Shared.Ornaments)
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
local OrnamentCard = require(UI.OrnamentCard)

local DataController = require(script.Parent.DataController)

local ShelfController = {}

-- Set by HudController so the reveal card can fly into the Shelf button (avoids a require loop).
ShelfController.FlyTarget = nil :: (() -> Vector2?)?
ShelfController.OnFlyIn = nil :: (() -> ())?

local panel: C.Panel
local ui: { [string]: any } = {}
local selectedArea = Config.Areas[1].Id
local cardStops: { () -> () } = {}

local function shelf(): { [string]: number }
	return DataController.Get("Shelf") or {}
end

local function areaUnlocked(id: string): boolean
	local areas = DataController.Get("Areas")
	return id == Config.Areas[1].Id or (areas ~= nil and areas[id] == true)
end

------------------------------------------------------------------------
-- Detail / reveal card (shared look)

local revealGui: ScreenGui
local revealRoot: Frame

local function bigCard(ornamentId: string, opts: { [string]: any }): (Frame, () -> ())
	local o = Ornaments.ById[ornamentId]
	local count = opts.Count or 1
	-- Count 1 draws it as found without a count chip (the count goes in a chip under the card).
	local card, stop = OrnamentCard.Make({ Ornament = o, Count = 1, Size = UDim2.fromOffset(260, 320) })
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.48)

	local face = card:FindFirstChild("Face") :: Frame
	local nameLabel = face:FindFirstChild("OrnamentName") :: TextLabel
	nameLabel.Size = UDim2.new(1, -16, 0.12, 0)
	nameLabel.Position = UDim2.new(0, 8, 0.7, 0)
	nameLabel.TextWrapped = false
	local max = nameLabel:FindFirstChildOfClass("UITextSizeConstraint")
	if max then
		max.MaxTextSize = 26
	end

	C.Label({
		Name = "TierName",
		Text = string.upper(Theme.TierName(o.Tier)) .. "!",
		TextSize = 30,
		Stroke = 3.5,
		Size = UDim2.new(1, -16, 0.12, 0),
		Position = UDim2.new(0, 8, 0.83, 0),
		Parent = face,
	})

	if opts.IsNew then
		local sticker = C.Chip({
			Name = "New",
			Grad = Theme.Buttons.Sun,
			Text = "NEW!",
			TextSize = 24,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -12, 0, 12),
			Size = UDim2.fromOffset(84, 40),
			Parent = card,
		})
		sticker.Rotation = 12
		sticker.ZIndex = 6
		UIFx.Pop(sticker)
	elseif opts.Coins and opts.Coins > 0 then
		local chip = C.Chip({
			Name = "Coins",
			Grad = Theme.Buttons.Track,
			Icon = "Coin",
			Text = `+{Format.Short(opts.Coins)}`,
			TextColor = Theme.Colors.Coin,
			TextSize = 22,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, 10),
			Size = UDim2.fromOffset(130, 40),
			Parent = card,
		})
		chip.ZIndex = 6
	elseif opts.Found then
		C.Chip({
			Name = "Found",
			Grad = Theme.Buttons.Track,
			Text = `Found {count} time{if count == 1 then "" else "s"}`,
			TextSize = 18,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, 10),
			Size = UDim2.fromOffset(180, 36),
			Parent = card,
		}).ZIndex =
			6
	end
	return card, stop
end

local revealQueue: { { [string]: any } } = {}
local revealing = false

local REVEAL_TIME: { [string]: number } = {
	Frosty = 1.6,
	Sparkly = 1.8,
	Glacier = 2,
	DiamondIce = 2.6,
	Aurora = 3,
	Cosmic = 3.5,
	Secret = 4,
}

local function playReveal(job: { [string]: any })
	local o = Ornaments.ById[job.OrnamentId]
	if not o then
		return
	end
	local card, stop = bigCard(job.OrnamentId, job)
	card.Parent = revealRoot
	revealGui.Enabled = true

	-- Instant pop: 0 -> 1.1 -> 1.0, then a gentle bob.
	local s = UIFx.Scale(card)
	s.Scale = 0
	local up =
		UIFx.Tween(s, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.1 })
	Sound.Play(Sound.Names.Reveal, o.Tier)
	up.Completed:Wait()
	UIFx.Tween(s, TweenInfo.new(0.13, Enum.EasingStyle.Quad), { Scale = 1 })
	local stopBob = UIFx.Bob(card, 4)

	-- Tap anywhere to skip.
	local skipped = false
	local hit = Instance.new("TextButton")
	hit.Text = ""
	hit.BackgroundTransparency = 1
	hit.Size = UDim2.fromScale(1, 1)
	hit.ZIndex = 20
	hit.Parent = revealRoot
	hit.Activated:Connect(function()
		skipped = true
	end)

	local t0 = os.clock()
	local wait = REVEAL_TIME[o.Tier] or 2
	while not skipped and os.clock() - t0 < wait do
		task.wait(0.05)
	end
	hit:Destroy()
	stopBob()

	-- Fly into the Shelf button.
	local target = ShelfController.FlyTarget and ShelfController.FlyTarget()
	if target then
		local rootPos = revealRoot.AbsolutePosition
		local scale = Root.CurrentScale(revealRoot)
		local local2 = (target - rootPos) / scale
		local fly = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		UIFx.Tween(card, fly, { Position = UDim2.fromOffset(local2.X, local2.Y) })
		UIFx.Tween(s, fly, { Scale = 0.1 }).Completed:Wait()
		if ShelfController.OnFlyIn then
			ShelfController.OnFlyIn()
		end
	else
		UIFx.Tween(s, Theme.Tween.PanelOut, { Scale = 0 }).Completed:Wait()
	end
	stop()
	card:Destroy()
end

function ShelfController.Reveal(ornamentId: string, tierId: string?, isNew: boolean?, coins: number?)
	table.insert(revealQueue, { OrnamentId = ornamentId, TierId = tierId, IsNew = isNew, Coins = coins })
	if revealing then
		return
	end
	revealing = true
	task.spawn(function()
		while #revealQueue > 0 do
			playReveal(table.remove(revealQueue, 1) :: any)
		end
		revealGui.Enabled = false
		revealing = false
	end)
end

------------------------------------------------------------------------
-- Shelf panel

local function clearGrid()
	for _, s in cardStops do
		s()
	end
	table.clear(cardStops)
	for _, child in ui.grid:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	for _, child in ui.secret:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function showDetail(ornamentId: string, count: number)
	if ui.detail then
		ui.detail.stop()
		ui.detail.frame:Destroy()
		ui.detail = nil
	end
	local frame = Instance.new("TextButton")
	frame.Name = "Detail"
	frame.Text = ""
	frame.AutoButtonColor = false
	frame.BackgroundColor3 = Theme.Colors.DimColor
	frame.BackgroundTransparency = 0.4
	frame.Size = UDim2.fromScale(1, 1)
	frame.ZIndex = 20
	frame.Parent = panel.Card
	Theme.Corner(frame, UDim.new(0, 22))
	local card, stop = bigCard(ornamentId, { Found = true, Count = count })
	card.Position = UDim2.fromScale(0.5, 0.48)
	card.Parent = frame
	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Scale = 0.85
	fit.Parent = frame
	UIFx.Pop(card)
	ui.detail = { frame = frame, stop = stop }
	frame.Activated:Connect(function()
		Sound.Play(Sound.Names.Close)
		stop()
		frame:Destroy()
		ui.detail = nil
	end)
end

local function refreshGlobe()
	local owned = shelf()
	local have = 0
	for _, o in Ornaments.List do
		if o.Main and (owned[o.Id] or 0) > 0 then
			have += 1
		end
	end
	local total = Ornaments.MainCount
	local earned = DataController.Get("GoldenGlobe") == true
	ui.globeBar:Set(have / total)
	ui.globeBar.Label.Text = if earned then "GOLDEN GLOBE!" else `Golden Globe {have} / {total}`
	-- The globe icon grows a little as the bar fills.
	UIFx.Tween(UIFx.Scale(ui.globeIcon), Theme.Tween.Pop, { Scale = 0.85 + 0.3 * (have / total) })
	if have >= total and not ui.stopGlobePulse then
		ui.stopGlobePulse = UIFx.Pulse(ui.globeIcon, 1.18)
	end
end

local function refreshTabs()
	for _, area in Config.Areas do
		local b = ui.tabs.Buttons[area.Id]
		if b then
			local locked = not areaUnlocked(area.Id)
			local label = if locked then `{area.Name} {Format.Short(area.Price)}` else area.Name
			b:SetText(label)
		end
	end
end

local function refreshGrid()
	if not panel.IsOpen then
		return
	end
	clearGrid()
	local owned = shelf()
	local order = 0
	for _, o in Ornaments.List do
		if o.AreaId == selectedArea then
			order += 1
			local count = owned[o.Id] or 0
			local card, stop = OrnamentCard.Make({
				Ornament = o,
				Count = count,
				Size = UDim2.fromOffset(96, 112),
				LayoutOrder = order,
				Parent = ui.grid,
				OnClick = if count > 0
					then function()
						showDetail(o.Id, count)
					end
					else nil,
			})
			table.insert(cardStops, stop)
			UIFx.Pop(card)
		end
	end
	local secret = Ornaments.ById.GlobeCeption
	if secret then
		local count = owned[secret.Id] or 0
		local _, stop = OrnamentCard.Make({
			Ornament = secret,
			Count = count,
			Wide = true,
			Size = UDim2.new(1, 0, 1, 0),
			Parent = ui.secret,
			OnClick = if count > 0
				then function()
					showDetail(secret.Id, count)
				end
				else nil,
		})
		table.insert(cardStops, stop)
	end

	-- Locked area: an UNLOCK pill over the grid.
	local area
	for _, a in Config.Areas do
		if a.Id == selectedArea then
			area = a
		end
	end
	local locked = area and not areaUnlocked(area.Id)
	if locked and area then
		local coins = DataController.Get("Coins") or 0
		ui.unlock:SetText(`UNLOCK {Format.Short(area.Price)}`)
		ui.unlock:SetEnabled(coins >= area.Price)
		ui.unlock:Show()
	else
		ui.unlock.Root.Visible = false
	end
end

local function build()
	panel = C.Panel({ Name = "Shelf", Title = "TREASURE SHELF", Kind = "Sky", Icon = "Shelf" })
	local body = panel.Body

	ui.globeBar = C.Bar({
		Name = "GoldenGlobe",
		Grad = Theme.Buttons.Sun,
		Text = "Golden Globe 0 / 21",
		TextSize = 20,
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, -60, 0, 30),
		Parent = body,
	})
	local icon = Icons.Make("Globe", 48)
	icon.AnchorPoint = Vector2.new(1, 0)
	icon.Position = UDim2.new(1, -4, 0, -4)
	icon.Parent = body
	ui.globeIcon = icon

	local items = {}
	for _, area in Config.Areas do
		table.insert(items, { Id = area.Id, Text = area.Name, Width = 170 })
	end
	ui.tabs = C.Tabs({
		Items = items,
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 0, 40),
		Parent = body,
		OnSelect = function(id)
			selectedArea = id
			refreshGrid()
		end,
	})

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Scroll"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(0, 90)
	scroll.Size = UDim2.new(1, 0, 1, -90)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Theme.Colors.Ink
	scroll.ZIndex = 3
	scroll.Parent = body
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = scroll
	C.List(scroll, Enum.FillDirection.Vertical, 12)

	local grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromOffset(4 * 96 + 3 * 12, 2 * 112 + 12)
	grid.LayoutOrder = 1
	grid.Parent = scroll
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(96, 112)
	layout.CellPadding = UDim2.fromOffset(12, 12)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = grid
	ui.grid = grid

	local secret = Instance.new("Frame")
	secret.Name = "Secret"
	secret.BackgroundTransparency = 1
	secret.Size = UDim2.fromOffset(4 * 96 + 3 * 12, 64)
	secret.LayoutOrder = 2
	secret.Parent = scroll
	ui.secret = secret

	ui.unlock = C.Button({
		Name = "Unlock",
		Kind = "Mint",
		Icon = "Lock",
		Text = "UNLOCK",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, 90 + 6 + 112),
		Size = UDim2.fromOffset(220, 60),
		Visible = false,
		ZIndex = 10,
		Parent = body,
		OnClick = function()
			Remotes.Event(Remotes.Events.RequestUnlockArea):FireServer(selectedArea)
		end,
	})

	panel.OnOpen = function()
		refreshTabs()
		refreshGlobe()
		ui.tabs:Select(selectedArea)
	end
	panel.OnClose = function()
		if ui.detail then
			ui.detail.stop()
			ui.detail.frame:Destroy()
			ui.detail = nil
		end
		task.delay(0.2, function()
			if not panel.IsOpen then
				clearGrid()
			end
		end)
	end

	revealGui, revealRoot = Root.Screen("GiftReveal", 25)
	revealGui.Enabled = false
end

------------------------------------------------------------------------

function ShelfController.Open()
	panel:Open()
end

function ShelfController.Toggle()
	panel:Toggle()
end

function ShelfController.Init()
	build()
end

function ShelfController.Start()
	local player = Players.LocalPlayer

	Remotes.Event(Remotes.Events.GiftOpened).OnClientEvent:Connect(function(ornamentId, tierId, isNew, coins)
		ShelfController.Reveal(ornamentId, tierId, isNew, coins)
	end)

	-- Shared treasure you grabbed: commons get a toast, Glacier and up get the card (server banners do the rest).
	Remotes.Event(Remotes.Events.TreasureClaimed).OnClientEvent:Connect(function(_, who, ornamentId, tierId)
		if who ~= player then
			return
		end
		local o = Ornaments.ById[ornamentId]
		if not o then
			return
		end
		if Theme.TierRank(tierId) >= 3 then
			ShelfController.Reveal(ornamentId, tierId, nil, nil)
		else
			Announce.Toast(o.Name, tierId, "Shelf")
		end
	end)

	local function onData()
		if panel.IsOpen then
			refreshTabs()
			refreshGlobe()
			refreshGrid()
		end
	end
	DataController.OnChanged("Shelf", onData)
	DataController.OnChanged("Areas", onData)
	DataController.OnChanged("GoldenGlobe", onData)
	DataController.OnChanged("Coins", function(coins)
		if panel.IsOpen and ui.unlock.Root.Visible then
			for _, a in Config.Areas do
				if a.Id == selectedArea then
					ui.unlock:SetEnabled((coins or 0) >= a.Price)
				end
			end
		end
	end)
end

return ShelfController
