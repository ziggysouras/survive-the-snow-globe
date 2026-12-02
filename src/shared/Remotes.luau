--!strict
-- Every RemoteEvent / RemoteFunction name in the game. Add new ones here only.
-- Server: Remotes.Setup() once at boot creates them. Anyone: Remotes.Event(name) / Remotes.Function(name).
-- Rule: the server decides everything. Client requests are asks, never facts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

Remotes.Events = table.freeze({
	-- server -> client
	CycleChanged = "CycleChanged", -- (state: string, endsAt: number (workspace:GetServerTimeNow()), shakeIndex: number, isMega: boolean)
	HoldSpotsChanged = "HoldSpotsChanged", -- (activeSpots: { BasePart })
	HoldChanged = "HoldChanged", -- (spot: BasePart?) you are now holding / released
	Tossed = "Tossed", -- (lostSnowflakes: number, savedByAngel: boolean)
	ShakeSurvived = "ShakeSurvived", -- (streak: number, multiplier: number)
	TreasureSpawned = "TreasureSpawned", -- (treasureId: string, tierId: string, position: Vector3)
	TreasureClaimed = "TreasureClaimed", -- (treasureId: string, player: Player, ornamentId: string, tierId: string)
	GiftReady = "GiftReady", -- (position: Vector3) your Gift landed; touch it or fire RequestOpenGift
	TreasureRemoved = "TreasureRemoved", -- (treasureId: string) a shared treasure despawned unclaimed
	GiftOpened = "GiftOpened", -- (ornamentId: string, tierId: string, isNew: boolean, coins: number, pity: number)
	Banner = "Banner", -- (text: string, tierId: string?) server-wide announcement
	DataChanged = "DataChanged", -- (key: string, value: any) a top-level key of the player's data/session changed
	Notify = "Notify", -- (text: string, kind: "Info" | "Error" | "Success")

	-- client -> server
	RequestHold = "RequestHold", -- (spot: BasePart)
	RequestRelease = "RequestRelease", -- ()
	RequestSell = "RequestSell", -- ()
	RequestUpgrade = "RequestUpgrade", -- (upgrade: "Satchel" | "Boots" | "Magnet")
	RequestUnlockArea = "RequestUnlockArea", -- (areaId: string)
	RequestOpenGift = "RequestOpenGift", -- ()
	RequestClaimAdvent = "RequestClaimAdvent", -- ()
})

Remotes.Functions = table.freeze({
	GetData = "GetData", -- () -> (data snapshot, session snapshot)
})

local FOLDER_NAME = "Remotes"

function Remotes.Setup()
	assert(RunService:IsServer(), "Remotes.Setup is server-only")
	local folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) or Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in Remotes.Events do
		if not folder:FindFirstChild(name) then
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = folder
		end
	end
	for _, name in Remotes.Functions do
		if not folder:FindFirstChild(name) then
			local f = Instance.new("RemoteFunction")
			f.Name = name
			f.Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
end

local function getFolder(): Instance
	return ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

function Remotes.Event(name: string): RemoteEvent
	assert(Remotes.Events[name], "Unknown remote event: " .. name)
	return getFolder():WaitForChild(name) :: RemoteEvent
end

function Remotes.Function(name: string): RemoteFunction
	assert(Remotes.Functions[name], "Unknown remote function: " .. name)
	return getFolder():WaitForChild(name) :: RemoteFunction
end

return table.freeze(Remotes)
