--!strict
-- OWNER: ui thread.
-- Shop panel (UI spec 11), Berry ribbon, two tabs:
--   Upgrades: Satchel, Boots, Scoop Magnet rows (level pips, next value, coin price) + area unlocks.
--   Robux: game passes (Big Satchel, Auto-Sell, Frost Trail VIP) and products (Snow Day, Snow Angel x3,
--          Giant's Hug), using the ids in Config.GamePasses / Config.DevProducts (0 = "Soon").
-- Calm shop: no SALE!, no timers, no rarity colours, nothing random for sale.
-- Opens only from the Shop/Upgrades buttons or walking into the Toy Shop; never right after a toss.
-- The Toy Shop SELL button lives on the HUD (HudController).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CycleState = require(ReplicatedStorage.Shared.CycleState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local UI = script.Parent.Parent:WaitForChild("UI")
local Theme = require(UI.Theme)
local UIFx = require(UI.UIFx)
local C = require(UI.Components)
local Icons = require(UI.Icons)
local Format = require(UI.Format)
local Sound = require(UI.Sound)
local Zones = require(UI.Zones)
local Passes = require(UI.Passes)

local DataController = require(script.Parent.DataController)

local ShopController = {}

local panel: C.Panel
local ui: { [string]: any } = {}
local currentTab = "Upgrades"

local UPGRADES = {
	{
		Id = "Satchel",
		Name = "Satchel",
		Icon = "Satchel",
		Value = function(v: number)
			return `{Format.Commas(v)} snow`
		end,
	},
	{
		Id = "Boots",
		Name = "Boots",
		Icon = "Boots",
		Value = function(v: number)
			return `Speed {v}`
		end,
	},
	{
		Id = "Magnet",
		Name = "Scoop Magnet",
		Icon = "Magnet",
		Value = function(v: number)
			return if v <= 0 then "None" else `{v} studs`
		end,
	},
}

local STORE = {
	{ Kind = "Pass", Id = "BigSatchel", Name = "Big Satchel", Icon = "Satchel", Line = "Carry 2x snow" },
	{ Kind = "Pass", Id = "AutoSell", Name = "Auto-Sell", Icon = "Sell", Line = "Sell from anywhere" },
	{
		Kind = "Pass",
		Id = "FrostTrailVIP",
		Name = "Frost Trail VIP",
		Icon = "Trail",
		Line = "Snow trail + chat tag",
	},
	{
		Kind = "Product",
		Id = "SnowDay",
		Name = "Snow Day",
		Icon = "Sun",
		Line = "2x snow for everyone, 15 min",
	},
	{
		Kind = "Product",
		Id = "SnowAngel3",
		Name = "Snow Angel x3",
		Icon = "Angel",
		Line = "Keep your snow when tossed",
	},
	{
		Kind = "Product",
		Id = "GiantsHug",
		Name = "Giant's Hug",
		Icon = "Hug",
		Line = "Confetti with your name",
	},
}

------------------------------------------------------------------------
-- Prices from Roblox (cached). Only for ids that exist.

local priceCache: { [string]: string } = {}

local function robuxPrice(kind: string, id: number, done: (string) -> ())
	local key = `{kind}:{id}`
	if priceCache[key] then
		done(priceCache[key])
		return
	end
	task.spawn(function()
		local ok, info = pcall(function()
			return MarketplaceService:GetProductInfo(
				id,
				if kind == "Pass" then Enum.InfoType.GamePass else Enum.InfoType.Product
			)
		end)
		local price = if ok and info and info.PriceInRobux then Format.Commas(info.PriceInRobux) else "Buy"
		priceCache[key] = price
		done(price)
	end)
end

------------------------------------------------------------------------
-- Build

local function pips(parent: Instance, level: number, max: number): Frame
	local row = Instance.new("Frame")
	row.Name = "Pips"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(0, max * 20, 0, 16)
	C.List(
		row,
		Enum.FillDirection.Horizontal,
		5,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Center
	)
	for i = 1, max do
		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(15, 15)
		dot.LayoutOrder = i
		if i <= level then
			Theme.Fill(dot, Theme.Buttons.Grape)
		else
			dot.BackgroundColor3 = Theme.Colors.FrostDeep
		end
		Theme.Corner(dot, UDim.new(1, 0))
		Theme.Stroke(dot, 2)
		dot.Parent = row
	end
	row.Parent = parent
	return row
end

local function upgradeRow(def: { [string]: any }, order: number): Frame
	local card = C.Card({ Name = def.Id, Size = UDim2.new(1, -12, 0, 76), LayoutOrder = order })
	local icon = Icons.Make(def.Icon, 58)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 10, 0.5, 0)
	icon.Parent = card

	local name = C.Label({
		Name = "Title",
		Text = def.Name,
		Dark = true,
		TextSize = 22,
		XAlign = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(80, 8),
		Size = UDim2.new(0.45, -80, 0, 26),
		Parent = card,
	})
	name.ZIndex = 4
	local value = C.Label({
		Name = "Value",
		Text = "",
		Dark = true,
		Font = Theme.Fonts.Body,
		TextSize = Theme.Text.Body,
		XAlign = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(80, 52),
		Size = UDim2.new(0.6, -80, 0, 18),
		Parent = card,
	})
	value.ZIndex = 4

	local buy = C.Button({
		Name = "Buy",
		Kind = "Mint",
		Icon = "Coin",
		Text = "0",
		TextSize = 22,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, -2),
		Size = UDim2.fromOffset(Theme.Sizes.SmallPill.X, 50),
		Parent = card,
		Sound = Sound.Names.Buy,
		OnClick = function()
			Remotes.Event(Remotes.Events.RequestUpgrade):FireServer(def.Id)
		end,
	})
	local max, _ = C.Chip({
		Name = "Max",
		Grad = Theme.Buttons.Sun,
		Text = "MAX",
		TextSize = 24,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, -2),
		Size = UDim2.fromOffset(110, 46),
		Visible = false,
		Parent = card,
	})
	ui["row" .. def.Id] = { Card = card, Value = value, Buy = buy, Max = max, Def = def }
	return card
end

local function areaRow(area: { [string]: any }, order: number): Frame
	local card = C.Card({ Name = area.Id, Size = UDim2.new(1, -12, 0, 64), LayoutOrder = order })
	local icon = Icons.Make("Lock", 48)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 12, 0.5, 0)
	icon.Parent = card
	C.Label({
		Text = area.Name,
		Dark = true,
		TextSize = 22,
		XAlign = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(74, 6),
		Size = UDim2.new(0.55, -74, 0, 26),
		Parent = card,
	}).ZIndex =
		4
	C.Label({
		Text = `Rarer finds x{area.AuroraCosmicMultiplier}`,
		Dark = true,
		Font = Theme.Fonts.Body,
		TextSize = Theme.Text.Body,
		XAlign = Enum.TextXAlignment.Left,
		Position = UDim2.fromOffset(74, 36),
		Size = UDim2.new(0.55, -74, 0, 18),
		Parent = card,
	}).ZIndex =
		4
	local buy = C.Button({
		Name = "Buy",
		Kind = "Mint",
		Icon = "Coin",
		Text = Format.Short(area.Price),
		TextSize = 22,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, -2),
		Size = UDim2.fromOffset(Theme.Sizes.SmallPill.X, 46),
		Parent = card,
		Sound = Sound.Names.Buy,
		OnClick = function()
			Remotes.Event(Remotes.Events.RequestUnlockArea):FireServer(area.Id)
		end,
	})
	local open, _ = C.Chip({
		Name = "Open",
		Grad = Theme.Buttons.Mint,
		Text = "OPEN",
		TextSize = 22,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, -2),
		Size = UDim2.fromOffset(110, 42),
		Visible = false,
		Parent = card,
	})
	ui["area" .. area.Id] = { Buy = buy, Open = open, Area = area, Icon = icon }
	return card
end

local function storeCard(item: { [string]: any }, order: number): Frame
	local card = C.Card({ Name = item.Id, Size = UDim2.fromOffset(170, 150), LayoutOrder = order })
	local icon = Icons.Make(item.Icon, 52)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 8)
	icon.Parent = card
	C.Label({
		Text = item.Name,
		Dark = true,
		TextSize = Theme.Text.Card,
		Position = UDim2.fromOffset(6, 62),
		Size = UDim2.new(1, -12, 0, 20),
		Parent = card,
	}).ZIndex =
		4
	local line = C.Label({
		Name = "Line",
		Text = item.Line,
		Dark = true,
		Font = Theme.Fonts.Body,
		TextSize = 14,
		Wrap = true,
		Position = UDim2.fromOffset(6, 82),
		Size = UDim2.new(1, -12, 0, 18),
		Parent = card,
	})
	line.ZIndex = 4

	local id = if item.Kind == "Pass"
		then (Config.GamePasses :: any)[item.Id]
		else (Config.DevProducts :: any)[item.Id]
	local buy = C.Button({
		Name = "Buy",
		Kind = if id and id ~= 0 then "Mint" else "Disabled",
		Icon = "Robux",
		Text = if id and id ~= 0 then "..." else "Soon",
		TextSize = 20,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -10),
		Size = UDim2.fromOffset(130, 40),
		Parent = card,
		OnClick = function()
			if not id or id == 0 then
				return
			end
			local player = Players.LocalPlayer
			if item.Kind == "Pass" then
				MarketplaceService:PromptGamePassPurchase(player, id)
			else
				MarketplaceService:PromptProductPurchase(player, id)
			end
		end,
	})
	if not id or id == 0 then
		buy:SetEnabled(false)
	else
		robuxPrice(item.Kind, id, function(price)
			buy:SetText(price)
		end)
	end
	local owned, _ = C.Chip({
		Name = "Owned",
		Grad = Theme.Buttons.Mint,
		Text = "OWNED",
		TextSize = 20,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		Size = UDim2.fromOffset(120, 36),
		Visible = false,
		Parent = card,
	})
	ui["store" .. item.Id] = { Buy = buy, Owned = owned, Line = line, Item = item }
	return card
end

local function scroller(name: string, parent: Instance): ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = name
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(0, 52)
	scroll.Size = UDim2.new(1, 0, 1, -52)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = Theme.Colors.Ink
	scroll.Visible = false
	scroll.ZIndex = 3
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.Parent = scroll
	scroll.Parent = parent
	return scroll
end

------------------------------------------------------------------------
-- Refresh

local function refreshUpgrades()
	local levels = DataController.Get("Upgrades") or {}
	local coins = DataController.Get("Coins") or 0
	for _, def in UPGRADES do
		local row = ui["row" .. def.Id]
		local cfg = (Config.Upgrades :: any)[def.Id]
		local level = math.clamp(levels[def.Id] or 1, 1, #cfg.Levels)
		local old = row.Card:FindFirstChild("Pips")
		if old then
			old:Destroy()
		end
		local p = pips(row.Card, level, #cfg.Levels)
		p.Position = UDim2.fromOffset(80, 34)
		local maxed = level >= #cfg.Levels
		if maxed then
			row.Value.Text = def.Value(cfg.Levels[level])
			row.Buy.Root.Visible = false
			row.Max.Visible = true
		else
			local price = cfg.Prices[level + 1]
			row.Value.Text = `{def.Value(cfg.Levels[level])}  >  {def.Value(cfg.Levels[level + 1])}`
			row.Max.Visible = false
			row.Buy.Root.Visible = true
			row.Buy:SetText(Format.Short(price))
			row.Buy:SetEnabled(coins >= price)
			if row.Buy.Label then
				row.Buy.Label.TextColor3 = if coins >= price then Theme.Colors.Snow else Theme.Colors.PriceBad
			end
		end
	end
	local areas = DataController.Get("Areas") or {}
	for i, area in Config.Areas do
		if i > 1 then
			local row = ui["area" .. area.Id]
			local unlocked = areas[area.Id] == true
			row.Buy.Root.Visible = not unlocked
			row.Open.Visible = unlocked
			row.Buy:SetEnabled(coins >= area.Price)
			if row.Buy.Label then
				row.Buy.Label.TextColor3 = if coins >= area.Price
					then Theme.Colors.Snow
					else Theme.Colors.PriceBad
			end
		end
	end
end

local function refreshStore()
	local angels = DataController.Get("SnowAngels") or 0
	for _, item in STORE do
		local entry = ui["store" .. item.Id]
		if item.Kind == "Pass" then
			local owns = Passes.Owns(item.Id)
			entry.Owned.Visible = owns
			entry.Buy.Root.Visible = not owns
		elseif item.Id == "SnowAngel3" then
			entry.Line.Text = if angels > 0 then `You have {angels}` else item.Line
		end
	end
end

local function selectTab(id: string)
	currentTab = id
	ui.upgrades.Visible = id == "Upgrades"
	ui.robux.Visible = id == "Robux"
	if id == "Upgrades" then
		refreshUpgrades()
	else
		refreshStore()
	end
end

local function build()
	panel = C.Panel({ Name = "Shop", Title = "SHOP", Kind = "Berry", Icon = "Shop" })
	local body = panel.Body

	ui.tabs = C.Tabs({
		Items = {
			{ Id = "Upgrades", Text = "Upgrades", Icon = "Upgrade", Width = 170 },
			{ Id = "Robux", Text = "Robux", Icon = "Robux", Width = 150 },
		},
		Position = UDim2.fromOffset(0, 4),
		Size = UDim2.new(1, 0, 0, 40),
		Parent = body,
		OnSelect = selectTab,
	})

	local upgrades = scroller("Upgrades", body)
	C.List(upgrades, Enum.FillDirection.Vertical, 10)
	for i, def in UPGRADES do
		upgradeRow(def, i).Parent = upgrades
	end
	for i, area in Config.Areas do
		if i > 1 then
			areaRow(area, 10 + i).Parent = upgrades
		end
	end
	ui.upgrades = upgrades

	local robux = scroller("Robux", body)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(170, 150)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.FillDirectionMaxCells = 3
	grid.Parent = robux
	for i, item in STORE do
		storeCard(item, i).Parent = robux
	end
	ui.robux = robux

	panel.OnOpen = function()
		ui.tabs:Select(currentTab)
	end
end

------------------------------------------------------------------------

function ShopController.Open(tab: string?)
	if tab then
		currentTab = tab
	end
	if panel.IsOpen then
		ui.tabs:Select(currentTab)
	else
		panel:Open()
	end
end

-- Opens on `tab`, or closes if already showing that tab.
function ShopController.Toggle(tab: string?)
	if panel.IsOpen and (tab == nil or tab == currentTab) then
		panel:Close()
	else
		ShopController.Open(tab)
	end
end

function ShopController.Close()
	panel:Close()
end

function ShopController.Init()
	build()
end

function ShopController.Start()
	local function refresh()
		if panel.IsOpen then
			if currentTab == "Upgrades" then
				refreshUpgrades()
			else
				refreshStore()
			end
		end
	end
	DataController.OnChanged("Coins", refresh)
	DataController.OnChanged("Upgrades", function()
		if panel.IsOpen then
			Sound.Play(Sound.Names.Buy)
		end
		refresh()
	end)
	DataController.OnChanged("Areas", refresh)
	DataController.OnChanged("SnowAngels", refresh)
	Passes.OnChanged(refresh)

	-- Walking into the Toy Shop opens the Upgrades tab once per visit.
	-- Never right after a toss (the toss screen never sells) and never during Warning/Shake.
	local lastToss = -math.huge
	local phase: string? = nil
	Remotes.Event(Remotes.Events.Tossed).OnClientEvent:Connect(function()
		lastToss = os.clock()
	end)
	Remotes.Event(Remotes.Events.CycleChanged).OnClientEvent:Connect(function(state)
		phase = state
	end)
	local wasInside = false
	while true do
		local inside = Zones.IsInToyShop()
		if inside and not wasInside then
			local calm = phase ~= CycleState.Warning and phase ~= CycleState.Shake
			if calm and os.clock() - lastToss > 8 and not panel.IsOpen then
				ShopController.Open("Upgrades")
				UIFx.Punch(panel.Card, 1.02)
			end
		end
		wasInside = inside
		task.wait(0.25)
	end
end

return ShopController
