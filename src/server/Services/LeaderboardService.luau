--!strict
-- OWNER: chase thread.
-- In-world boards: Rarest Find and Best Streak (OrderedDataStore).
-- Contract: read numbers from Shared.Config, names from Shared.Remotes, tags from Config.Tags.
--
-- Map setup: tag a flat BasePart "Leaderboard" (Config.Tags.Leaderboard) and give it the attribute
-- Board = "RarestFind" or "BestStreak". The board is drawn on the part's Front face.
-- Scores upload every Config.Leaderboards.RefreshInterval seconds and when a player leaves.
-- DataStores fail in Studio without API access; every call is pcall'd so the game keeps running.

local CollectionService = game:GetService("CollectionService")
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Rarity = require(ReplicatedStorage.Shared.Rarity)

local DataService = require(script.Parent.DataService)

type Entry = { userId: number, score: number }
type BoardDef = {
	id: string,
	title: string,
	storeName: string,
	score: (Player) -> number,
	format: (number) -> string,
}

local LeaderboardService = {}

local BOARDS: { [string]: BoardDef } = {
	RarestFind = {
		id = "RarestFind",
		title = "RAREST FIND",
		storeName = Config.Leaderboards.RarestFindStore,
		score = function(player)
			local data = DataService.Get(player)
			return if data then data.RarestFindRank or 0 else 0
		end,
		format = function(score)
			local tier = Rarity.Tiers[score]
			return if tier then tier.Name else "-"
		end,
	},
	BestStreak = {
		id = "BestStreak",
		title = "BEST STREAK",
		storeName = Config.Leaderboards.BestStreakStore,
		score = function(player)
			local data = DataService.Get(player)
			return if data then data.BestStreak or 0 else 0
		end,
		format = function(score)
			return `{score} shakes`
		end,
	},
}

local stores: { [string]: OrderedDataStore? } = {}
local cache: { [string]: { Entry } } = {}
local names: { [number]: string } = {}

local function storeFor(def: BoardDef): OrderedDataStore?
	if stores[def.id] == nil then
		local ok, store = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, def.storeName)
		stores[def.id] = if ok then store else nil
	end
	return stores[def.id]
end

local function nameOf(userId: number): string
	if names[userId] then
		return names[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		names[userId] = player.DisplayName
		return player.DisplayName
	end
	local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
	names[userId] = if ok and name then name else "Someone"
	return names[userId]
end

-- Keeps BestStreak in step with the live streak, in case nothing else has written it yet.
local function syncBestStreak(player: Player)
	local data = DataService.Get(player)
	local session = DataService.Session(player)
	if data and session and (session.Streak or 0) > (data.BestStreak or 0) then
		DataService.Update(player, "BestStreak", function()
			return session.Streak
		end)
	end
end

local function upload(player: Player)
	syncBestStreak(player)
	for _, def in BOARDS do
		local store = storeFor(def)
		local score = def.score(player)
		if store and score > 0 then
			pcall(store.SetAsync, store, tostring(player.UserId), score)
		end
	end
end

local function fetch(def: BoardDef)
	local store = storeFor(def)
	if not store then
		return
	end
	local ok, pages = pcall(store.GetSortedAsync, store, false, Config.Leaderboards.TopCount)
	if not ok or not pages then
		return
	end
	local entries: { Entry } = {}
	for _, item in (pages :: DataStorePages):GetCurrentPage() do
		local userId = tonumber(item.key)
		if userId then
			table.insert(entries, { userId = userId, score = item.value })
		end
	end
	cache[def.id] = entries
end

---------------------------------------------------------------------------
-- Drawing (bright, chunky, Fredoka One; matches Config.Style)
---------------------------------------------------------------------------

local ROW_COLORS = {
	Config.Style.Colors.Gold,
	Color3.fromRGB(205, 220, 235),
	Color3.fromRGB(240, 160, 110),
}

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Config.Style.Font
	l.TextColor3 = Config.Style.Colors.Snow
	l.TextScaled = true
	local stroke = Instance.new("UIStroke")
	stroke.Color = Config.Style.Colors.Ink
	stroke.Thickness = 3
	stroke.Parent = l
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local function buildGui(part: BasePart, def: BoardDef): Frame
	local old = part:FindFirstChild("BoardGui")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "BoardGui"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = part

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Config.Style.Colors.Sky
	bg.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.04, 0)
	corner.Parent = bg
	local stroke = Instance.new("UIStroke")
	stroke.Color = Config.Style.Colors.Ink
	stroke.Thickness = 8
	stroke.Parent = bg
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 210, 235))
	grad.Parent = bg

	local header = Instance.new("Frame")
	header.Size = UDim2.fromScale(1, 0.16)
	header.BackgroundColor3 = Config.Style.Colors.Candy
	header.Parent = bg
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0.25, 0)
	hc.Parent = header
	label(header, {
		Size = UDim2.fromScale(0.9, 0.8),
		Position = UDim2.fromScale(0.05, 0.1),
		Text = def.title,
	})

	local list = Instance.new("Frame")
	list.Name = "Rows"
	list.BackgroundTransparency = 1
	list.Size = UDim2.fromScale(0.92, 0.8)
	list.Position = UDim2.fromScale(0.04, 0.18)
	list.Parent = bg
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0.008, 0)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	return list
end

local function draw(part: BasePart)
	local def = BOARDS[part:GetAttribute("Board") :: any]
	if not def then
		return
	end
	local rows = buildGui(part, def)
	local entries = cache[def.id] or {}
	local rowHeight = 1 / Config.Leaderboards.TopCount - 0.008
	if #entries == 0 then
		label(rows, { Size = UDim2.fromScale(1, rowHeight * 2), Text = "Be the first!" })
		return
	end
	for i, e in entries do
		local row = Instance.new("Frame")
		row.LayoutOrder = i
		row.Size = UDim2.fromScale(1, rowHeight)
		row.BackgroundColor3 = ROW_COLORS[i] or Config.Style.Colors.Snow
		row.BackgroundTransparency = if i <= 3 then 0 else 0.35
		row.Parent = rows
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0.3, 0)
		rc.Parent = row
		label(
			row,
			{ Size = UDim2.fromScale(0.12, 0.8), Position = UDim2.fromScale(0.02, 0.1), Text = `#{i}` }
		)
		label(row, {
			Size = UDim2.fromScale(0.5, 0.7),
			Position = UDim2.fromScale(0.15, 0.15),
			Text = nameOf(e.userId),
			TextXAlignment = Enum.TextXAlignment.Left,
		})
		local value = label(row, {
			Size = UDim2.fromScale(0.32, 0.7),
			Position = UDim2.fromScale(0.66, 0.15),
			Text = def.format(e.score),
			TextXAlignment = Enum.TextXAlignment.Right,
		})
		local tier = if def.id == "RarestFind" then Rarity.Tiers[e.score] else nil
		if tier then
			value.TextColor3 = Color3.fromRGB(tier.Color[1], tier.Color[2], tier.Color[3])
		end
	end
end

local function drawAll()
	for _, part in CollectionService:GetTagged(Config.Tags.Leaderboard) do
		if part:IsA("BasePart") then
			draw(part)
		end
	end
end

local function refresh()
	for _, player in Players:GetPlayers() do
		upload(player)
	end
	for _, def in BOARDS do
		fetch(def)
	end
	drawAll()
end

function LeaderboardService.Init() end

function LeaderboardService.Start()
	CollectionService:GetInstanceAddedSignal(Config.Tags.Leaderboard):Connect(function(part)
		if part:IsA("BasePart") then
			draw(part)
		end
	end)
	Players.PlayerRemoving:Connect(upload)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			upload(player)
		end
	end)
	drawAll()
	while true do
		task.spawn(refresh)
		task.wait(Config.Leaderboards.RefreshInterval)
	end
end

return LeaderboardService
