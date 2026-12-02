--!strict
-- OWNER: ui thread. Which game passes the local player owns, for display only (satchel cap, OWNED chips,
-- Auto-Sell button). The server checks ownership itself before granting anything.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Passes = {}

local owned: { [string]: boolean } = {}
local listeners: { () -> () } = {}

local function changed()
	for _, fn in listeners do
		task.spawn(fn)
	end
end

local function check(name: string)
	local id = (Config.GamePasses :: any)[name]
	if not id or id == 0 then
		return
	end
	local ok, result = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(Players.LocalPlayer.UserId, id)
	end)
	if ok and result ~= owned[name] then
		owned[name] = result
		changed()
	end
end

function Passes.Start()
	for name in Config.GamePasses do
		task.spawn(check, name)
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if player ~= Players.LocalPlayer or not purchased then
			return
		end
		for name, id in Config.GamePasses do
			if id == passId then
				owned[name] = true
				changed()
			end
		end
	end)
end

function Passes.Owns(name: string): boolean
	return owned[name] == true
end

function Passes.OnChanged(fn: () -> ())
	table.insert(listeners, fn)
end

return Passes
