--!strict
-- OWNER: core thread.
-- Each Warning: lights ceil(players * 0.4) random HoldSpot parts (gold glow + light pillar + HOLD prompt), 2 seats each.
-- Holds are asked for by the ProximityPrompt or Remotes RequestHold, and checked here (phase, distance, free seat).
-- Holding = the character is pinned to a seat beside the spot until TreasureRain starts (or RequestRelease).
-- Others call: IsHolding(player), LockHolds() (TossService, at the toss moment), ActiveSpots().

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CycleState = require(ReplicatedStorage.Shared.CycleState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local CoreMath = require(script.Parent.Parent.Lib.CoreMath)

type ActiveSpot = {
	seats: { Player | false },
	prompt: ProximityPrompt,
	visuals: { Instance },
}
type Hold = { spot: BasePart, seat: number, root: BasePart }

local HoldSpotService = {}

local DataService
local rng = Random.new()
local active: { [BasePart]: ActiveSpot } = {}
local holds: { [Player]: Hold } = {}
local accepting = false -- true from Warning until the toss moment

local holdSpotsChanged: RemoteEvent
local holdChanged: RemoteEvent
local notify: RemoteEvent

local SEATS = Config.HoldSpots.SeatsPerSpot
local GOLD = Config.Style.Colors.Gold

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or not root or hum.Health <= 0 then
		return nil, nil
	end
	return root, hum
end

-- Distance from a point to the spot's box (so tall lampposts measure from their side, not their middle).
local function distanceToSpot(spot: BasePart, point: Vector3): number
	local p = spot.CFrame:PointToObjectSpace(point)
	local h = spot.Size / 2
	local clamped =
		Vector3.new(math.clamp(p.X, -h.X, h.X), math.clamp(p.Y, -h.Y, h.Y), math.clamp(p.Z, -h.Z, h.Z))
	return (p - clamped).Magnitude
end

local function seatCFrame(spot: BasePart, seat: number, hum: Humanoid, root: BasePart): CFrame
	-- Seats alternate around the spot: +X side, -X side, +Z side, -Z side.
	local sideX = spot.Size.X / 2 + Config.HoldSpots.SeatSideGap + root.Size.X / 2
	local sideZ = spot.Size.Z / 2 + Config.HoldSpots.SeatSideGap + root.Size.Z / 2
	local offsets = {
		Vector3.new(sideX, 0, 0),
		Vector3.new(-sideX, 0, 0),
		Vector3.new(0, 0, sideZ),
		Vector3.new(0, 0, -sideZ),
	}
	local offset = offsets[((seat - 1) % #offsets) + 1]
	local flat = spot.CFrame * CFrame.new(offset)
	local bottom = spot.Position.Y - spot.Size.Y / 2
	local pos = Vector3.new(flat.X, bottom + hum.HipHeight + root.Size.Y / 2, flat.Z)
	return CFrame.lookAt(pos, Vector3.new(spot.Position.X, pos.Y, spot.Position.Z))
end

local function freeSeats(info: ActiveSpot): number
	local n = 0
	for _, who in info.seats do
		if who == false then
			n += 1
		end
	end
	return n
end

local function refreshPrompt(info: ActiveSpot)
	local free = freeSeats(info)
	info.prompt.ObjectText = if free == 1
		then "1 seat left!"
		elseif free == 0 then "Full"
		else `{free} seats left`
	info.prompt.Enabled = accepting and free > 0
end

local function setSessionHold(player: Player, spot: BasePart?)
	if DataService and DataService.UpdateSession then
		DataService.UpdateSession(player, "HoldingSpot", function()
			return spot
		end)
	end
end

local function release(player: Player)
	local hold = holds[player]
	if not hold then
		return
	end
	holds[player] = nil
	local info = active[hold.spot]
	if info then
		info.seats[hold.seat] = false
		refreshPrompt(info)
	end
	if hold.root.Parent then
		hold.root.Anchored = false
	end
	holdChanged:FireClient(player, nil)
	setSessionHold(player, nil)
end

local function tryHold(player: Player, spot: any)
	if not accepting or typeof(spot) ~= "Instance" or not spot:IsA("BasePart") then
		return
	end
	local info = active[spot :: BasePart]
	if not info then
		return
	end
	local current = holds[player]
	if current and current.spot == spot then
		return
	end
	local root, hum = rootOf(player)
	if not root or not hum then
		return
	end
	if distanceToSpot(spot, root.Position) > Config.HoldSpots.MaxHoldDistance then
		notify:FireClient(player, "Get closer to grab on!", "Error")
		return
	end
	local seat = table.find(info.seats, false)
	if not seat then
		notify:FireClient(player, "That spot is full! Find another one!", "Error")
		return
	end
	if current then
		release(player)
	end
	info.seats[seat] = player
	holds[player] = { spot = spot, seat = seat, root = root }
	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	root.CFrame = seatCFrame(spot, seat, hum, root)
	refreshPrompt(info)
	holdChanged:FireClient(player, spot)
	setSessionHold(player, spot)
end

local function makeVisuals(spot: BasePart, info: ActiveSpot)
	local highlight = Instance.new("Highlight")
	highlight.Name = "HoldGlow"
	highlight.FillColor = GOLD
	highlight.FillTransparency = 0.45
	highlight.OutlineColor = Color3.new(1, 1, 1)
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = spot
	highlight.Parent = spot
	table.insert(info.visuals, highlight)

	-- A soft gold pillar of light rising from the top of the spot, visible from across the globe.
	local height = Config.HoldSpots.BeamHeight
	local width = math.clamp(math.max(spot.Size.X, spot.Size.Z) + 2, 4, 10)
	local pillar = Instance.new("Part")
	pillar.Name = "HoldBeam"
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Size = Vector3.new(height, width, width)
	pillar.CFrame = CFrame.new(spot.Position + Vector3.new(0, spot.Size.Y / 2 + height / 2, 0))
		* CFrame.Angles(0, 0, math.rad(90))
	pillar.Material = Enum.Material.Neon
	pillar.Color = GOLD
	pillar.Transparency = 0.6
	pillar.Anchored = true
	pillar.CanCollide = false
	pillar.CanQuery = false
	pillar.CanTouch = false
	pillar.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Brightness = 3
	light.Range = 18
	light.Parent = pillar
	pillar.Parent = spot
	table.insert(info.visuals, pillar)
end

local function activate(spot: BasePart)
	local attach = Instance.new("Attachment")
	attach.Name = "HoldPromptAttachment"
	-- Prompt sits near the ground so it's in reach on tall props.
	attach.WorldPosition =
		Vector3.new(spot.Position.X, spot.Position.Y - spot.Size.Y / 2 + 3, spot.Position.Z)
	attach.Parent = spot

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "HoldPrompt"
	prompt.ActionText = "HOLD ON!"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = Config.HoldSpots.MaxHoldDistance + 2
	prompt.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	prompt.Style = Enum.ProximityPromptStyle.Default
	prompt.Parent = attach

	local seats = table.create(SEATS, false) :: { Player | false }
	local info: ActiveSpot = { seats = seats, prompt = prompt, visuals = { attach } }
	active[spot] = info
	spot:SetAttribute("HoldActive", true)
	makeVisuals(spot, info)
	refreshPrompt(info)

	prompt.Triggered:Connect(function(player)
		local hold = holds[player]
		if hold and hold.spot == spot then
			release(player)
		else
			tryHold(player, spot)
		end
	end)
end

local function deactivateAll()
	accepting = false
	for player in holds do
		release(player)
	end
	for spot, info in active do
		for _, v in info.visuals do
			v:Destroy()
		end
		spot:SetAttribute("HoldActive", nil)
	end
	table.clear(active)
	holdSpotsChanged:FireAllClients({})
end

local function lightUpSpots()
	deactivateAll()
	local spots: { BasePart } = {}
	for _, inst in CollectionService:GetTagged(Config.Tags.HoldSpot) do
		if inst:IsA("BasePart") and inst:IsDescendantOf(workspace) then
			table.insert(spots, inst)
		end
	end
	if #spots == 0 then
		warn("[HoldSpotService] no parts tagged HoldSpot; nobody can survive the shake")
		return
	end
	local count = CoreMath.ActiveSpotCount(
		#Players:GetPlayers(),
		#spots,
		Config.HoldSpots.ActiveRatio,
		Config.HoldSpots.MinActive
	)
	local chosen: { BasePart } = {}
	for _, i in
		CoreMath.PickDistinct(#spots, count, function()
			return rng:NextNumber()
		end)
	do
		table.insert(chosen, spots[i])
	end
	accepting = true
	for _, spot in chosen do
		activate(spot)
	end
	holdSpotsChanged:FireAllClients(chosen)
end

function HoldSpotService.Init()
	holdSpotsChanged = Remotes.Event(Remotes.Events.HoldSpotsChanged)
	holdChanged = Remotes.Event(Remotes.Events.HoldChanged)
	notify = Remotes.Event(Remotes.Events.Notify)
end

function HoldSpotService.Start()
	DataService = require(script.Parent.DataService) :: any
	local CycleService = require(script.Parent.CycleService) :: any

	CycleService.OnStateChanged(function(state: string)
		if state == CycleState.Warning then
			lightUpSpots()
		elseif state == CycleState.TreasureRain or state == CycleState.Collect then
			deactivateAll()
		end
	end)

	Remotes.Event(Remotes.Events.RequestHold).OnServerEvent:Connect(tryHold)
	Remotes.Event(Remotes.Events.RequestRelease).OnServerEvent:Connect(release)

	-- Late joiners see which spots are glowing.
	Players.PlayerAdded:Connect(function(player)
		if next(active) then
			local list = {}
			for spot in active do
				table.insert(list, spot)
			end
			holdSpotsChanged:FireClient(player, list)
		end
	end)
	Players.PlayerRemoving:Connect(release)
	local function watchCharacter(player: Player)
		player.CharacterRemoving:Connect(function()
			release(player)
		end)
	end
	for _, p in Players:GetPlayers() do
		watchCharacter(p)
	end
	Players.PlayerAdded:Connect(watchCharacter)
end

function HoldSpotService.IsHolding(player: Player): boolean
	return holds[player] ~= nil
end

-- Stop new holds (and hide prompts). Called at the toss moment so a grab after it can't dodge the toss.
function HoldSpotService.LockHolds()
	accepting = false
	for _, info in active do
		refreshPrompt(info)
	end
end

function HoldSpotService.ActiveSpots(): { BasePart }
	local list = {}
	for spot in active do
		table.insert(list, spot)
	end
	return list
end

return HoldSpotService
