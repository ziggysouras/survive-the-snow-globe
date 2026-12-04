--!strict
-- OWNER: data/money thread.
-- Game passes and developer products with an idempotent ProcessReceipt.
-- Never sells odds, luck, Gifts, extra treasure, a Shake Now button, or anything that helps survival.
-- Snow Angel is bought in the shop only; nothing here ever prompts it (the toss screen must not either).
--
-- For other threads (all server-side):
--   MonetizationService.HasPass(player, "BigSatchel" | "AutoSell" | "FrostTrailVIP"): boolean
--   MonetizationService.SatchelCapMultiplier(player): number      -- core/shop multiply the carry cap by this
--   MonetizationService.SnowflakeMultiplier(): number             -- core multiplies snowflake coins by this (Snow Day)
--   MonetizationService.SnowDayEndsAt(): number                   -- workspace:GetServerTimeNow(); 0 when off
--   MonetizationService.ConsumeSnowAngel(player): boolean         -- toss calls this; true = satchel kept
-- Clients: player attributes Pass_BigSatchel / Pass_AutoSell / Pass_FrostTrailVIP (true when owned),
-- and the "Passes" session key via DataController ("Session.Passes").
-- Client shop prompts buys directly: MarketplaceService:PromptGamePassPurchase / PromptProductPurchase
-- with ids from Config.GamePasses / Config.DevProducts (skip any id that is still 0).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataService = require(script.Parent.DataService)
local Receipts = require(script.Parent.Parent.Lib.Receipts)

local MonetizationService = {}

local passes: { [Player]: { [string]: boolean } } = {}
local snowDayEndsAt = 0
local banner: RemoteEvent
local notify: RemoteEvent

local function passNameFromId(id: number): string?
	if id == 0 then
		return nil
	end
	for name, passId in Config.GamePasses do
		if passId == id then
			return name
		end
	end
	return nil
end

local function productNameFromId(id: number): string?
	if id == 0 then
		return nil
	end
	for name, productId in Config.DevProducts do
		if productId == id then
			return name
		end
	end
	return nil
end

local function grantPass(player: Player, name: string)
	local owned = passes[player]
	if not owned then
		owned = {}
		passes[player] = owned
	end
	owned[name] = true
	player:SetAttribute("Pass_" .. name, true)
	DataService.UpdateSession(player, "Passes", function()
		return table.clone(owned)
	end)
end

local function loadPasses(player: Player)
	for name, id in Config.GamePasses do
		if id ~= 0 then
			local ok, owns =
				pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
			if ok and owns and player.Parent == Players then
				grantPass(player, name)
			end
		end
	end
end

local function say(player: Player, text: string)
	notify:FireClient(player, text, "Success")
end

-- Each handler runs without yielding, so grant + record can't be interleaved with a retry.
local productHandlers: { [string]: (Player) -> () } = {
	SnowDay = function(player)
		local now = workspace:GetServerTimeNow()
		snowDayEndsAt = math.max(snowDayEndsAt, now) + Config.SnowDayDuration
		banner:FireAllClients(`❄️ {player.DisplayName} started SNOW DAY! Double snowflakes!`, nil)
	end,
	SnowAngel3 = function(player)
		DataService.Update(player, "SnowAngels", function(old)
			return (old or 0) + Config.SnowAngelsPerPurchase
		end)
		say(player, `You got {Config.SnowAngelsPerPurchase} Snow Angels!`)
	end,
	GiantsHug = function(player)
		banner:FireAllClients(`🤗 {player.DisplayName} gave the globe a big hug!`, nil)
	end,
}

local function processReceipt(info: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(info.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retries when they rejoin
	end
	local data = DataService.Get(player)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- profile still loading
	end
	local receiptId = tostring(info.PurchaseId)
	if Receipts.Has(data.PurchaseHistory, receiptId) then
		return Enum.ProductPurchaseDecision.PurchaseGranted -- already granted earlier
	end
	local name = productNameFromId(info.ProductId)
	local handler = name and productHandlers[name]
	if not handler then
		warn(`[Snow Globe] unknown developer product {info.ProductId}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, err = pcall(handler, player)
	if not ok then
		warn(`[Snow Globe] product {name} failed: {err}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	DataService.Update(player, "PurchaseHistory", function(history)
		Receipts.Record(history, receiptId, Config.PurchaseHistoryLimit)
		return history
	end)
	DataService.Save(player) -- receipt id reaches the store before we confirm
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.Init()
	banner = Remotes.Event(Remotes.Events.Banner)
	notify = Remotes.Event(Remotes.Events.Notify)
end

function MonetizationService.Start()
	MarketplaceService.ProcessReceipt = processReceipt

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, wasPurchased)
		local name = passNameFromId(passId)
		if wasPurchased and name then
			grantPass(player, name)
			say(player, "Thanks! Your pass is ready!")
		end
	end)

	DataService.OnPlayerReady(loadPasses)
	Players.PlayerRemoving:Connect(function(player)
		passes[player] = nil
	end)
end

function MonetizationService.HasPass(player: Player, name: string): boolean
	local owned = passes[player]
	return owned ~= nil and owned[name] == true
end

function MonetizationService.SatchelCapMultiplier(player: Player): number
	return if MonetizationService.HasPass(player, "BigSatchel") then Config.BigSatchelMultiplier else 1
end

function MonetizationService.SnowflakeMultiplier(): number
	return if workspace:GetServerTimeNow() < snowDayEndsAt then Config.SnowDayMultiplier else 1
end

function MonetizationService.SnowDayEndsAt(): number
	return if workspace:GetServerTimeNow() < snowDayEndsAt then snowDayEndsAt else 0
end

-- Spends one Snow Angel charge. True means the toss should keep the satchel.
function MonetizationService.ConsumeSnowAngel(player: Player): boolean
	local data = DataService.Get(player)
	if not data or data.SnowAngels <= 0 then
		return false
	end
	return DataService.Update(player, "SnowAngels", function(old)
		return old - 1
	end)
end

return MonetizationService
