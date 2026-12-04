--!strict
-- OWNER: data/money thread. The ONLY module that writes saved data.
-- Others call: Get, Session, Update, AddCoins, OnPlayerReady, WhenReady.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataSchema = require(ReplicatedStorage.Shared.DataSchema)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)

type Data = DataSchema.Data
type Session = DataSchema.Session

local DataService = {}

local store = ProfileStore.New(DataSchema.StoreName, DataSchema.Template)
local profiles: { [Player]: any } = {}
local sessions: { [Player]: Session } = {}
local readyCallbacks: { (Player) -> () } = {}

local dataChanged: RemoteEvent

local function sendKey(player: Player, key: string, value: any)
	if dataChanged then
		dataChanged:FireClient(player, key, value)
	end
end

local function setupLeaderstats(player: Player, data: Data)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = data.Coins
	coins.Parent = stats
	stats.Parent = player
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		player:Kick("Couldn't load your snow globe data. Please rejoin!")
		return
	end
	profile:AddUserId(player.UserId)
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		player:Kick("Your data was loaded on another server. Please rejoin!")
	end)
	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	sessions[player] = { Satchel = 0, Streak = 0, HoldingSpot = nil }
	setupLeaderstats(player, profile.Data)
	for _, cb in readyCallbacks do
		task.spawn(cb, player)
	end
end

function DataService.Init()
	dataChanged = Remotes.Event(Remotes.Events.DataChanged)
end

function DataService.Start()
	Remotes.Function(Remotes.Functions.GetData).OnServerInvoke = function(player: Player)
		local profile = profiles[player]
		return if profile then profile.Data else nil, sessions[player]
	end
	for _, p in Players:GetPlayers() do
		task.spawn(onPlayerAdded, p)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			profile:EndSession()
		end
		profiles[player] = nil
		sessions[player] = nil
	end)
end

-- Saved data, or nil while loading.
function DataService.Get(player: Player): Data?
	local profile = profiles[player]
	return if profile then profile.Data else nil
end

-- Session-only data (satchel, streak, hold), or nil while loading.
function DataService.Session(player: Player): Session?
	return sessions[player]
end

-- Change one top-level key of saved data and tell the client.
-- Example: DataService.Update(player, "Pity", function(old) return old + 1 end)
function DataService.Update(player: Player, key: string, fn: (any) -> any): boolean
	local data = DataService.Get(player) :: any
	if not data then
		return false
	end
	data[key] = fn(data[key])
	sendKey(player, key, data[key])
	if key == "Coins" then
		local ls = player:FindFirstChild("leaderstats")
		local c = ls and ls:FindFirstChild("Coins") :: IntValue?
		if c then
			c.Value = data.Coins
		end
	end
	return true
end

-- Change one session key and tell the client.
function DataService.UpdateSession(player: Player, key: string, fn: (any) -> any): boolean
	local s = sessions[player] :: any
	if not s then
		return false
	end
	s[key] = fn(s[key])
	sendKey(player, "Session." .. key, s[key])
	return true
end

function DataService.AddCoins(player: Player, amount: number): boolean
	return DataService.Update(player, "Coins", function(old)
		return math.max(0, old + math.floor(amount))
	end)
end

-- Spend coins if the player has enough. Returns true when spent.
function DataService.SpendCoins(player: Player, amount: number): boolean
	local data = DataService.Get(player)
	if not data or data.Coins < amount then
		return false
	end
	return DataService.AddCoins(player, -amount)
end

-- Force a save now (used after purchases). Safe to call when the profile is gone.
function DataService.Save(player: Player)
	local profile = profiles[player]
	if profile and profile:IsActive() then
		profile:Save()
	end
end

-- Runs fn for every player once their data is loaded (including players already loaded).
function DataService.OnPlayerReady(fn: (Player) -> ())
	table.insert(readyCallbacks, fn)
	for player in profiles do
		task.spawn(fn, player)
	end
end

return DataService
