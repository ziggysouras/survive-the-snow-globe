--!strict
-- OWNER: ui thread. Client-side "where am I?" checks used only to decide which button to show.
-- The server re-checks everything (Server Decides Everything); these are hints for the HUD.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)

local Zones = {}

function Zones.RootPosition(): Vector3?
	local character = Players.LocalPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return if hrp then hrp.Position else nil
end

local function box(inst: Instance): (CFrame?, Vector3?)
	if inst:IsA("BasePart") then
		return inst.CFrame, inst.Size
	elseif inst:IsA("Model") then
		return inst:GetBoundingBox()
	end
	return nil, nil
end

-- Distance from pos to the closest point on the (oriented) box of a part or model. 0 when inside.
function Zones.Distance(inst: Instance, pos: Vector3): number
	local cf, size = box(inst)
	if not cf or not size then
		return math.huge
	end
	local rel = cf:PointToObjectSpace(pos)
	local half = size / 2
	local clamped = Vector3.new(
		math.clamp(rel.X, -half.X, half.X),
		math.clamp(rel.Y, -half.Y, half.Y),
		math.clamp(rel.Z, -half.Z, half.Z)
	)
	return (rel - clamped).Magnitude
end

-- Nearest instance in `list` within maxDistance, and its distance.
function Zones.Nearest(list: { Instance }, pos: Vector3, maxDistance: number): (Instance?, number)
	local best, bestDist = nil, maxDistance
	for _, inst in list do
		if inst.Parent then
			local d = Zones.Distance(inst, pos)
			if d <= bestDist then
				best, bestDist = inst, d
			end
		end
	end
	return best, bestDist
end

-- Standing in (or right next to) a Toy Shop sell zone.
function Zones.IsInToyShop(): boolean
	local pos = Zones.RootPosition()
	if not pos then
		return false
	end
	local shop = Zones.Nearest(CollectionService:GetTagged(Config.Tags.ToyShop), pos, 4)
	return shop ~= nil
end

-- The nearest gate to a locked area within range, or nil.
function Zones.NearLockedGate(unlocked: { [string]: boolean }?, range: number): Instance?
	local pos = Zones.RootPosition()
	if not pos then
		return nil
	end
	local locked = {}
	for _, gate in CollectionService:GetTagged(Config.Tags.AreaGate) do
		local id = gate:GetAttribute("AreaId")
		if typeof(id) == "string" and not (unlocked and unlocked[id]) then
			table.insert(locked, gate)
		end
	end
	return (Zones.Nearest(locked, pos, range))
end

return Zones
