--!strict
-- OWNER: fx thread.
-- World effects: snowflake pickup pops, toss trail + dizzy stars, survive sparkle, hold spot glow,
-- treasure beams, rarity finds (Frosty puff ... Cosmic sky + slow-mo, Globe-ception name on the glass),
-- the Golden Globe over the head, and the Frost Trail VIP trail.
--
-- Everything is client-only and cosmetic. Bursts use Emit() (no always-on emitters), particle counts
-- drop on touch-only devices, and far-away Golden Globes are hidden.
--
-- Player attributes this reads (set by the server, data/money thread):
--   GoldenGlobe (bool)        -- owns the Golden Globe
--   GoldenGlobeRings (number) -- Cosmic ornaments owned (0-3), one color ring each
--   GoldenGlobeCrown (bool)   -- owns Globe-ception
--   Pass_FrostTrailVIP (bool) -- Frost Trail VIP pass
-- For the local player the same facts are also read from DataController (GoldenGlobe, Shelf).
--
-- Public API (UI thread may call):
--   FxController.PlayRarity(tierId, position, finder?, silent?)  -- the find effect for a tier
--   FxController.Confetti(position, color)               -- a small confetti pop (Gift box opening)
--
-- Studio only: hold Left Shift and press 1-7 (rarity finds), G (Golden Globe), R (add a ring),
-- C (crown), K (shake), M (Mega Shake), T (toss), B (treasure beam ahead), E (Golden Globe earned).

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Ornaments = require(ReplicatedStorage.Shared.Ornaments)
local Rarity = require(ReplicatedStorage.Shared.Rarity)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local DataController = require(script.Parent.DataController)
local ShakeController = require(script.Parent.ShakeController)
local SoundController = require(script.Parent.SoundController)

local FX = Config.Fx
local COLORS = Config.Style.Colors
local player = Players.LocalPlayer

local TEX = {
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
}

-- World colors match the UI spec (section 8) so cards, banners and beams agree.
local RARITY_COLOR: { [string]: Color3 } = {
	Frosty = Color3.fromHex("#DDEFFF"),
	Sparkly = Color3.fromHex("#5BE37D"),
	Glacier = Color3.fromHex("#3A9BFF"),
	DiamondIce = Color3.fromHex("#A66BFF"),
	Aurora = Color3.fromHex("#3BF5C8"),
	Cosmic = Color3.fromHex("#FF7AD9"),
	Secret = Color3.fromHex("#FFD54A"),
}
local AURORA_SEQ = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#3BF5C8")),
	ColorSequenceKeypoint.new(0.35, Color3.fromHex("#5B8CFF")),
	ColorSequenceKeypoint.new(0.7, Color3.fromHex("#C66BFF")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#FF7AD9")),
})
local RAINBOW_SEQ = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromHex("#FF7AD9")),
	ColorSequenceKeypoint.new(0.2, Color3.fromHex("#FFD54A")),
	ColorSequenceKeypoint.new(0.4, Color3.fromHex("#6BE58A")),
	ColorSequenceKeypoint.new(0.6, Color3.fromHex("#3BF5C8")),
	ColorSequenceKeypoint.new(0.8, Color3.fromHex("#5B8CFF")),
	ColorSequenceKeypoint.new(1, Color3.fromHex("#C66BFF")),
})
local CONFETTI = {
	Color3.fromHex("#FF7DB8"),
	Color3.fromHex("#5CC2FF"),
	Color3.fromHex("#6BE58A"),
	Color3.fromHex("#FFE066"),
	Color3.fromHex("#A98BFF"),
}
local RING_COLORS = { Color3.fromHex("#FF7AD9"), Color3.fromHex("#5CC2FF"), Color3.fromHex("#6BE58A") }
local WARM = Color3.fromRGB(255, 190, 90)
local SAFE = Color3.fromHex("#4CE07A")
local FLAKE = Color3.fromHex("#7FDBFF")
local INK = COLORS.Ink

local ATTR = {
	GoldenGlobe = "GoldenGlobe",
	Rings = "GoldenGlobeRings",
	Crown = "GoldenGlobeCrown",
	FrostTrail = "Pass_FrostTrailVIP",
}

local FxController = {}

local fxFolder: Folder
local colorCorrection: ColorCorrectionEffect
local particleScale = 1
local slowMoUntil = 0

-- Things the render loop animates.
local pulses: { { beam: Beam, w0: number, w1: number, phase: number } } = {}
local spinners: { (t: number, dt: number) -> boolean } = {} -- return false to remove

-- ============================================================ helpers

local function rank(tierId: string): number
	local tier = Rarity.ById[tierId :: any]
	return if tier then tier.Rank else 1
end

local function rootOf(p: Player?): BasePart?
	local char = p and p.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function attachmentAt(pos: Vector3, life: number?): Attachment
	local att = Instance.new("Attachment")
	att.WorldPosition = pos
	att.Parent = workspace.Terrain
	if life then
		Debris:AddItem(att, life)
	end
	return att
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new(a, b)
end

type Burst = {
	texture: string?,
	color: (Color3 | ColorSequence)?,
	count: number,
	size: NumberSequence?,
	transparency: NumberSequence?,
	speed: NumberRange?,
	lifetime: NumberRange?,
	spread: number?,
	accel: Vector3?,
	drag: number?,
	light: number?,
	rotSpeed: NumberRange?,
	direction: Enum.NormalId?,
}

-- One-shot particle burst at a point. Cleans itself up.
local function burst(pos: Vector3, b: Burst)
	local life = b.lifetime or NumberRange.new(0.6, 1)
	local att = attachmentAt(pos, life.Max + 0.2)
	local e = Instance.new("ParticleEmitter")
	e.Texture = b.texture or TEX.Sparkle
	local color = b.color or COLORS.Snow
	e.Color = if typeof(color) == "Color3" then ColorSequence.new(color) else color
	e.Size = b.size or seq(0.5, 0)
	e.Transparency = b.transparency
		or NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
	e.Speed = b.speed or NumberRange.new(6, 12)
	e.Lifetime = life
	e.SpreadAngle = Vector2.new(b.spread or 180, b.spread or 180)
	e.Acceleration = b.accel or Vector3.new(0, -8, 0)
	e.Drag = b.drag or 2
	e.LightEmission = b.light or 0.6
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = b.rotSpeed or NumberRange.new(-180, 180)
	e.EmissionDirection = b.direction or Enum.NormalId.Top
	e.Rate = 0
	if os.clock() < slowMoUntil then
		e.TimeScale = 0.35
	end
	e.Parent = att
	e:Emit(math.max(1, math.floor(b.count * particleScale + 0.5)))
end

-- Flat neon ring that grows and fades.
local function shockwave(pos: Vector3, color: Color3, size: number, seconds: number?)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.15, 1, 1)
	ring.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = fxFolder
	local t = seconds or 0.6
	TweenService:Create(
		ring,
		TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.15, size, size), Transparency = 1 }
	):Play()
	Debris:AddItem(ring, t + 0.1)
end

-- Vertical light beam. Returns the base attachment (destroy it to remove the beam).
local function lightBeam(
	pos: Vector3,
	color: Color3 | ColorSequence,
	height: number,
	width: number,
	life: number?
)
	local base = attachmentAt(pos, life)
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, height, 0)
	top.Parent = base
	local beam = Instance.new("Beam")
	beam.Attachment0 = base
	beam.Attachment1 = top
	beam.Color = if typeof(color) == "Color3" then ColorSequence.new(color) else color
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.6, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Width0 = width
	beam.Width1 = width * 0.5
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Brightness = 2
	beam.Segments = 1
	beam.Parent = base
	table.insert(pulses, { beam = beam, w0 = width, w1 = width * 0.5, phase = math.random() * 6 })
	local light = Instance.new("PointLight")
	light.Color = if typeof(color) == "Color3" then color else color.Keypoints[1].Value
	light.Range = 14
	light.Brightness = 2
	light.Parent = base
	return base
end

-- ============================================================ sky, tint, slow-mo

local tintToken = 0
local function tint(color: Color3, saturation: number, inTime: number, hold: number, outTime: number)
	tintToken += 1
	local token = tintToken
	TweenService:Create(colorCorrection, TweenInfo.new(inTime), {
		TintColor = color,
		Saturation = saturation,
		Brightness = 0.04,
	}):Play()
	task.delay(inTime + hold, function()
		if token == tintToken then
			TweenService:Create(colorCorrection, TweenInfo.new(outTime), {
				TintColor = Color3.new(1, 1, 1),
				Saturation = 0,
				Brightness = 0,
			}):Play()
		end
	end)
end

local cachedCenter: Vector3? = nil
local function globeCenter(): Vector3
	if cachedCenter then
		return cachedCenter
	end
	local sum, n = Vector3.zero, 0
	for _, tag in { Config.Tags.HoldSpot, Config.Tags.PlayerSpawn, Config.Tags.TossLanding } do
		for _, inst in CollectionService:GetTagged(tag) do
			if inst:IsA("BasePart") then
				sum += inst.Position
				n += 1
			end
		end
	end
	if n > 0 then
		cachedCenter = sum / n
		return sum / n
	end
	local root = rootOf(player)
	return if root then root.Position else Vector3.zero
end

local skyUntil = 0
local function auroraSky(seconds: number, colors: ColorSequence?)
	local now = os.clock()
	if now < skyUntil then
		skyUntil = math.max(skyUntil, now + seconds) -- already showing: just extend it
		return
	end
	skyUntil = now + seconds
	local center = globeCenter()
	local folder = Instance.new("Folder")
	folder.Name = "AuroraSky"
	folder.Parent = fxFolder
	local ribbons = {}
	for i = 1, 4 do
		local y = 95 + i * 14
		local z = (i - 2.5) * 45
		local a = attachmentAt(center + Vector3.new(-220, y, z))
		local b = attachmentAt(center + Vector3.new(220, y + 12, z + 20))
		folder.Destroying:Once(function()
			a:Destroy()
			b:Destroy()
		end)
		local beam = Instance.new("Beam")
		beam.Attachment0 = a
		beam.Attachment1 = b
		beam.Color = colors or AURORA_SEQ
		beam.Width0 = 34 + i * 6
		beam.Width1 = 50
		beam.FaceCamera = true
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = 3
		beam.Segments = 24
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = folder
		table.insert(ribbons, { beam = beam, phase = i * 1.3 })
	end
	tint(Color3.fromRGB(235, 220, 255), 0.25, 1, seconds - 2, 1.5)
	local start = now
	table.insert(spinners, function(t: number)
		local fadeIn = math.clamp((t - start) / 1, 0, 1)
		local fadeOut = math.clamp((skyUntil - t) / 1.5, 0, 1)
		local alpha = math.min(fadeIn, fadeOut)
		if alpha <= 0 and t > start + 1 then
			folder:Destroy()
			return false
		end
		local edge = 1 - alpha * 0.05
		local mid = 1 - alpha * 0.65
		for _, r in ribbons do
			local beam: Beam = r.beam
			beam.CurveSize0 = math.sin(t * 0.7 + r.phase) * 60
			beam.CurveSize1 = math.cos(t * 0.5 + r.phase) * 60
			beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.2, edge),
				NumberSequenceKeypoint.new(0.5, mid),
				NumberSequenceKeypoint.new(0.8, edge),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		return true
	end)
end

local fovBase: number? = nil
local function slowMo(seconds: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	slowMoUntil = os.clock() + seconds
	if fovBase == nil then
		fovBase = camera.FieldOfView
	end
	local base = fovBase :: number
	TweenService:Create(camera, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { FieldOfView = FX.SlowMoFov })
		:Play()
	task.delay(seconds, function()
		if os.clock() >= slowMoUntil - 0.01 then
			local back = TweenService:Create(
				camera,
				TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
				{ FieldOfView = base }
			)
			back.Completed:Once(function()
				fovBase = nil
			end)
			back:Play()
		end
	end)
end

-- Giant name written on the inside of the glass (Globe-ception).
local function nameOnGlass(name: string)
	local att =
		attachmentAt(globeCenter() + Vector3.new(0, FX.GlassNameHeight, 0), FX.GlobeCeptionNameSeconds + 1)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(90, 0, 26, 0) -- studs
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.MaxDistance = 2000
	gui.Parent = att
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = gui

	local function label(text: string, y: number, h: number, gradient: ColorSequence, stroke: Color3)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, h)
		l.Position = UDim2.fromScale(0, y)
		l.Font = Config.Style.Font
		l.Text = text
		l.TextScaled = true
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Parent = gui
		local g = Instance.new("UIGradient")
		g.Color = gradient
		g.Parent = l
		local s = Instance.new("UIStroke")
		s.Color = stroke
		s.Thickness = 5
		s.Parent = l
		return l, g
	end
	local _, nameGrad = label(name, 0, 0.62, RAINBOW_SEQ, Color3.fromHex("#FFD54A"))
	label("found GLOBE-CEPTION!", 0.62, 0.38, ColorSequence.new(Color3.fromHex("#FFF3B0"), COLORS.Gold), INK)

	TweenService
		:Create(scale, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	local dieAt = os.clock() + FX.GlobeCeptionNameSeconds
	table.insert(spinners, function(t: number)
		if not gui.Parent then
			return false
		end
		nameGrad.Rotation = (t * 120) % 360
		if t > dieAt - 0.5 then
			scale.Scale = math.max(0, (dieAt - t) / 0.5)
		end
		return t < dieAt
	end)
	-- Sparkle rain from the name.
	for i = 0, 5 do
		task.delay(i * 0.4, function()
			burst(att.WorldPosition, {
				color = CONFETTI[i % #CONFETTI + 1],
				count = 40,
				size = seq(1.2, 0),
				speed = NumberRange.new(10, 30),
				lifetime = NumberRange.new(1.5, 2.5),
				accel = Vector3.new(0, -12, 0),
				light = 1,
			})
		end)
	end
end

-- ============================================================ rarity finds

function FxController.Confetti(pos: Vector3, color: Color3?)
	for i = 1, 3 do
		burst(pos, {
			color = if i == 1 and color then color else CONFETTI[math.random(#CONFETTI)],
			count = 10,
			size = seq(0.45, 0.2),
			speed = NumberRange.new(10, 16),
			lifetime = NumberRange.new(0.8, 1.3),
			spread = 35,
			accel = Vector3.new(0, -30, 0),
			light = 0.2,
		})
	end
end

-- finder: the player who found it (for Globe-ception's name). isLocalFind: the local player found it.
-- silent: skip the find sound (the UI plays it for your own Gift reveal).
function FxController.PlayRarity(tierId: string, pos: Vector3, finder: Player?, silent: boolean?)
	local r = rank(tierId)
	local color = RARITY_COLOR[tierId] or COLORS.Snow
	local isLocal = finder == player
	local feet = pos - Vector3.new(0, 2.5, 0)

	-- Every tier: a snow puff.
	burst(pos, {
		texture = TEX.Smoke,
		color = COLORS.Snow,
		count = 10 + r * 2,
		size = seq(1.4, 3),
		transparency = seq(0.2, 1),
		speed = NumberRange.new(4, 8),
		lifetime = NumberRange.new(0.6, 0.9),
		accel = Vector3.zero,
		drag = 4,
		light = 0.1,
	})
	if not silent then
		SoundController.Play(if r >= 3 then "Rare" else "Puff", { pitch = 0.9 + r * 0.08, at = pos })
	end

	if r >= 2 then
		burst(pos, {
			color = color,
			count = 16 + r * 8,
			size = seq(0.6, 0),
			speed = NumberRange.new(8, 14 + r * 2),
			lifetime = NumberRange.new(0.7, 1.2),
			light = 1,
		})
	end
	if r >= 3 then
		local beamColor = if tierId == "Aurora"
			then AURORA_SEQ
			elseif tierId == "Secret" then RAINBOW_SEQ
			else color
		lightBeam(feet, beamColor, FX.TreasureBeamHeight, 1.5 + r * 0.6, 2 + r * 0.6)
		shockwave(feet, color, 14 + r * 4)
	end
	if r >= 4 then
		task.delay(0.15, function()
			shockwave(feet, Color3.new(1, 1, 1), 20 + r * 4, 0.8)
		end)
		burst(pos, {
			color = Color3.new(1, 1, 1),
			count = 30,
			size = seq(1, 0),
			speed = NumberRange.new(16, 26),
			lifetime = NumberRange.new(0.5, 0.8),
			light = 1,
		})
		if isLocal then
			ShakeController.Jolt(0.35)
		end
	end
	if r >= 5 then
		FxController.Confetti(pos, color)
		tint(Color3.fromRGB(225, 255, 245), 0.2, 0.4, 2, 1) -- soft aurora tint
	end
	if r >= 6 then
		auroraSky(FX.CosmicSkySeconds, if tierId == "Secret" then RAINBOW_SEQ else nil)
		slowMo(FX.SlowMoSeconds)
		if not silent then
			SoundController.Play("Fanfare")
		end
		for i = 1, 3 do
			task.delay(i * 0.3, function()
				FxController.Confetti(pos + Vector3.new(0, 2, 0), CONFETTI[i])
			end)
		end
	end
	if tierId == "Secret" and finder then
		nameOnGlass(finder.DisplayName)
	end
end

-- ============================================================ treasure + hold spot markers

local treasureMarkers: { [string]: Attachment } = {}

local function clearTreasure(id: string)
	local m = treasureMarkers[id]
	if m then
		m:Destroy()
		treasureMarkers[id] = nil
	end
end

local function onTreasureSpawned(id: string, tierId: string, position: Vector3)
	clearTreasure(id)
	local r = rank(tierId)
	local color = RARITY_COLOR[tierId] or COLORS.Snow
	local life = Config.Treasure.DespawnAfter + 1
	local marker = if r >= 3
		then lightBeam(
			position,
			if tierId == "Aurora" then AURORA_SEQ else color,
			FX.TreasureBeamHeight,
			1 + r * 0.4
		)
		else attachmentAt(position)
	Debris:AddItem(marker, life)
	treasureMarkers[id] = marker

	local glow = Instance.new("ParticleEmitter")
	glow.Texture = TEX.Sparkle
	glow.Color = ColorSequence.new(color)
	glow.Size = seq(0.5, 0)
	glow.Speed = NumberRange.new(1, 3)
	glow.SpreadAngle = Vector2.new(60, 60)
	glow.Lifetime = NumberRange.new(0.8, 1.4)
	glow.Rate = (4 + r * 2) * particleScale
	glow.LightEmission = 1
	glow.LightInfluence = 0
	glow.Acceleration = Vector3.new(0, 2, 0)
	glow.Parent = marker
	if r < 3 then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 8
		light.Brightness = 1.5
		light.Parent = marker
	end

	-- Aurora and up: everyone gets a "!" over it (visible through walls) and a guide line from their feet.
	if r >= 5 then
		local bill = Instance.new("BillboardGui")
		bill.Size = UDim2.fromOffset(64, 64)
		bill.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
		bill.AlwaysOnTop = true
		bill.LightInfluence = 0
		bill.Parent = marker
		local mark = Instance.new("TextLabel")
		mark.BackgroundTransparency = 1
		mark.Size = UDim2.fromScale(1, 1)
		mark.Font = Config.Style.Font
		mark.Text = "!"
		mark.TextScaled = true
		mark.TextColor3 = color
		mark.Parent = bill
		local stroke = Instance.new("UIStroke")
		stroke.Color = INK
		stroke.Thickness = 4
		stroke.Parent = mark
		table.insert(spinners, function(t: number)
			if not bill.Parent then
				return false
			end
			bill.StudsOffsetWorldSpace = Vector3.new(0, 7 + math.abs(math.sin(t * 4)) * 1.5, 0)
			return true
		end)
		local root = rootOf(player)
		if root then
			local from = root:FindFirstChild("FxGuide") :: Attachment?
			if not from then
				local a = Instance.new("Attachment")
				a.Name = "FxGuide"
				a.Position = Vector3.new(0, -2, 0)
				a.Parent = root
				from = a
			end
			local guide = Instance.new("Beam")
			guide.Attachment0 = from
			guide.Attachment1 = marker
			guide.Color = if tierId == "Aurora" then AURORA_SEQ else ColorSequence.new(color)
			guide.Width0 = 0.5
			guide.Width1 = 0.5
			guide.FaceCamera = true
			guide.LightEmission = 1
			guide.LightInfluence = 0
			guide.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.8),
				NumberSequenceKeypoint.new(0.5, 0.3),
				NumberSequenceKeypoint.new(1, 0.1),
			})
			guide.Parent = marker
		end
	end
end

local function onTreasureClaimed(id: string, finder: Player, _ornamentId: string, tierId: string)
	local marker = treasureMarkers[id]
	local pos = marker and marker.WorldPosition
	clearTreasure(id)
	local root = rootOf(finder)
	local at = if root then root.Position else pos
	if at then
		FxController.PlayRarity(tierId, at, finder)
	end
end

local holdGlows: { Instance } = {}
local function onHoldSpotsChanged(spots: { BasePart })
	for _, g in holdGlows do
		g:Destroy()
	end
	table.clear(holdGlows)
	for _, spot in spots or {} do
		if typeof(spot) ~= "Instance" or not spot:IsA("BasePart") then
			continue
		end
		local base = lightBeam(spot.Position - Vector3.new(0, spot.Size.Y / 2, 0), COLORS.Gold, 40, 3)
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = TEX.Sparkle
		sparkle.Color = ColorSequence.new(Color3.fromHex("#FFE066"))
		sparkle.Size = seq(0.6, 0)
		sparkle.Speed = NumberRange.new(2, 5)
		sparkle.SpreadAngle = Vector2.new(40, 40)
		sparkle.Lifetime = NumberRange.new(1, 1.6)
		sparkle.Rate = 8 * particleScale
		sparkle.LightEmission = 1
		sparkle.LightInfluence = 0
		sparkle.Parent = base
		shockwave(base.WorldPosition, COLORS.Gold, 12)
		table.insert(holdGlows, base)
	end
end

-- ============================================================ local player moments

local lastPop = 0
local lastSatchel: number? = nil
local function onSatchel(value: any)
	if type(value) ~= "number" then
		return
	end
	local prev = lastSatchel
	lastSatchel = value
	if prev == nil or value <= prev then
		return
	end
	local now = os.clock()
	if now - lastPop < FX.PickupPopThrottle then
		return
	end
	lastPop = now
	local root = rootOf(player)
	if root then
		burst(root.Position - Vector3.new(0, 1.5, 0), {
			color = FLAKE,
			count = 5,
			size = seq(0.45, 0),
			speed = NumberRange.new(5, 9),
			lifetime = NumberRange.new(0.3, 0.5),
			spread = 50,
			light = 1,
		})
		SoundController.Play("Pickup", { pitch = 1.1 })
	end
end

local function dizzyStars(seconds: number)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(4, 0, 2, 0)
	gui.StudsOffset = Vector3.new(0, 1.6, 0)
	gui.LightInfluence = 0
	gui.Parent = head
	local stars = {}
	for i = 1, 5 do
		local s = Instance.new("TextLabel")
		s.BackgroundTransparency = 1
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Size = UDim2.fromScale(0.3, 0.6)
		s.Font = Config.Style.Font
		s.Text = "★"
		s.TextScaled = true
		s.TextColor3 = Color3.fromHex("#FFE066")
		s.Parent = gui
		local st = Instance.new("UIStroke")
		st.Color = INK
		st.Thickness = 2
		st.Parent = s
		stars[i] = s
	end
	local dieAt = os.clock() + seconds
	table.insert(spinners, function(t: number)
		if not gui.Parent or t > dieAt then
			gui:Destroy()
			return false
		end
		for i, s in stars do
			local a = t * 5 + i * (math.pi * 2 / #stars)
			local depth = math.sin(a)
			s.Position = UDim2.fromScale(0.5 + math.cos(a) * 0.4, 0.5 + depth * 0.18)
			s.ZIndex = if depth > 0 then 2 else 1
			s.TextTransparency = if depth > 0 then 0 else 0.35
			s.Rotation = t * 200
		end
		return true
	end)
end

local function onTossed(_lost: number, savedByAngel: boolean)
	local root = rootOf(player)
	if not root then
		return
	end
	SoundController.Play("Toss")
	ShakeController.Jolt(1)
	burst(root.Position, {
		texture = TEX.Smoke,
		count = 16,
		size = seq(1.5, 3),
		transparency = seq(0.2, 1),
		speed = NumberRange.new(6, 12),
		lifetime = NumberRange.new(0.5, 0.8),
		accel = Vector3.zero,
		drag = 4,
		light = 0.1,
	})
	-- Swoosh trail while the server flies us across the globe.
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 1, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -1, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(COLORS.Snow, FLAKE)
	trail.Transparency = seq(0.2, 1)
	trail.Lifetime = 0.4
	trail.LightEmission = 0.6
	trail.FaceCamera = true
	trail.Parent = root
	Debris:AddItem(trail, Config.Toss.TweenTime + 0.5)
	Debris:AddItem(a0, Config.Toss.TweenTime + 0.5)
	Debris:AddItem(a1, Config.Toss.TweenTime + 0.5)

	task.delay(Config.Toss.TweenTime, function()
		local r = rootOf(player)
		if not r then
			return
		end
		SoundController.Play("Land")
		ShakeController.Jolt(0.6)
		local feet = r.Position - Vector3.new(0, 2.5, 0)
		shockwave(feet, COLORS.Snow, 10, 0.4)
		burst(feet, {
			texture = TEX.Smoke,
			count = 12,
			size = seq(1.2, 2.5),
			transparency = seq(0.2, 1),
			speed = NumberRange.new(8, 12),
			spread = 80,
			lifetime = NumberRange.new(0.5, 0.8),
			accel = Vector3.zero,
			drag = 5,
			light = 0.1,
		})
		if savedByAngel then
			SoundController.Play("Angel")
			shockwave(r.Position + Vector3.new(0, 3, 0), Color3.fromHex("#5CC2FF"), 6, 0.8)
			burst(
				r.Position,
				{ color = Color3.fromHex("#BFE6FF"), count = 30, speed = NumberRange.new(4, 8), light = 1 }
			)
		end
		dizzyStars(Config.Toss.DizzyTime)
	end)
end

local function onSurvived(streak: number, _multiplier: number)
	local root = rootOf(player)
	SoundController.Play("Survive", { pitch = 1 + math.min(streak, 10) * 0.05 })
	if root then
		local feet = root.Position - Vector3.new(0, 2.5, 0)
		shockwave(feet, SAFE, 10, 0.5)
		burst(root.Position, {
			color = SAFE,
			count = 18,
			size = seq(0.5, 0),
			speed = NumberRange.new(6, 10),
			spread = 60,
			lifetime = NumberRange.new(0.6, 0.9),
			light = 1,
		})
	end
end

local function onGiftOpened(
	_ornamentId: string,
	tierId: string,
	_isNew: boolean,
	_coins: number,
	_pity: number
)
	-- Matches the UI spec Gift reveal: the box wiggles 0.5 s, then pops open in the rarity color.
	task.delay(0.5, function()
		local root = rootOf(player)
		if root then
			FxController.Confetti(root.Position - Vector3.new(0, 1.5, 0), RARITY_COLOR[tierId])
			FxController.PlayRarity(tierId, root.Position, player, true) -- UI plays the Reveal sound
		end
	end)
end

local function onBanner(_text: string, tierId: string?)
	-- The UI draws the banner and plays its sound; this only adds the world/sky part.
	-- Server-wide moments for finds other players made from their own Gifts.
	if tierId == "Cosmic" or tierId == "Secret" then
		auroraSky(FX.CosmicSkySeconds, if tierId == "Secret" then RAINBOW_SEQ else nil)
	elseif tierId == "Aurora" then
		tint(Color3.fromRGB(225, 255, 245), 0.2, 0.4, 2, 1)
	end
end

-- ============================================================ Golden Globe

-- ready: we know the real state (local data loaded, or another player has been here a while),
-- so a change from not-owned to owned is a real "just earned it" moment, not a join.
type GlobeState = { owned: boolean, rings: number, crown: boolean, ready: boolean }
type Globe = {
	owner: Player,
	state: GlobeState,
	model: Model,
	staticParts: { BasePart },
	staticOffsets: { CFrame },
	rings: { { parts: { BasePart }, tilt: CFrame, speed: number, radius: number } },
	phase: number,
}

local globes: { [Player]: Globe } = {}
local seenState: { [Player]: GlobeState } = {}
local watchedAt: { [Player]: number } = {}
local OTHER_PLAYER_SETTLE = 20 -- seconds after joining before another player's globe change counts as "earned"

local function fxPart(shape: Enum.PartType, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

local UP_CYL = CFrame.Angles(0, 0, math.rad(90)) -- cylinders run along X; this stands them up

local function buildGlobe(owner: Player, state: GlobeState): Globe
	local s = FX.GlobeSize
	local model = Instance.new("Model")
	model.Name = "GoldenGlobe_" .. owner.Name
	local parts, offsets = {}, {}
	local function add(p: BasePart, offset: CFrame)
		p.Parent = model
		table.insert(parts, p)
		table.insert(offsets, offset)
		return p
	end

	local glass = add(
		fxPart(Enum.PartType.Ball, Vector3.one * s, Color3.fromRGB(200, 235, 255), Enum.Material.Glass),
		CFrame.identity
	)
	glass.Transparency = 0.45
	glass.Reflectance = 0.15
	add(fxPart(Enum.PartType.Ball, Vector3.one * s * 1.55, COLORS.Gold, Enum.Material.Neon), CFrame.identity).Transparency =
		0.9
	add(
		fxPart(Enum.PartType.Ball, Vector3.one * s * 0.3, COLORS.Gold, Enum.Material.Neon),
		CFrame.new(0, s * 0.05, 0)
	)
	add(
		fxPart(Enum.PartType.Cylinder, Vector3.new(s * 0.18, s * 0.78, s * 0.78), COLORS.Snow),
		CFrame.new(0, -s * 0.3, 0) * UP_CYL
	)
	add(
		fxPart(
			Enum.PartType.Cylinder,
			Vector3.new(s * 0.32, s * 0.9, s * 0.9),
			COLORS.Gold,
			Enum.Material.Metal
		),
		CFrame.new(0, -s * 0.55, 0) * UP_CYL
	).Reflectance =
		0.25
	add(
		fxPart(
			Enum.PartType.Cylinder,
			Vector3.new(s * 0.07, s * 0.96, s * 0.96),
			Color3.fromHex("#FFE066"),
			Enum.Material.Neon
		),
		CFrame.new(0, -s * 0.47, 0) * UP_CYL
	)
	local core = parts[1]
	model.PrimaryPart = core

	local light = Instance.new("PointLight")
	light.Color = WARM
	light.Range = 12
	light.Brightness = 2
	light.Parent = core

	local emberAtt = Instance.new("Attachment")
	emberAtt.Position = Vector3.new(0, -s * 0.4, 0)
	emberAtt.Parent = core
	local embers = Instance.new("ParticleEmitter")
	embers.Texture = TEX.Fire
	embers.Color = ColorSequence.new(Color3.fromHex("#FFE066"), Color3.fromRGB(255, 140, 40))
	embers.Size = seq(0.3, 0)
	embers.Speed = NumberRange.new(1.5, 3)
	embers.SpreadAngle = Vector2.new(35, 35)
	embers.Lifetime = NumberRange.new(1, 1.6)
	embers.Rate = 12 * particleScale
	embers.Acceleration = Vector3.new(0, 1.5, 0)
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Parent = emberAtt
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = TEX.Sparkle
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 245, 210))
	sparkle.Size = seq(0.35, 0)
	sparkle.Speed = NumberRange.new(1, 2)
	sparkle.Lifetime = NumberRange.new(0.6, 1)
	sparkle.Rate = 5 * particleScale
	sparkle.LightEmission = 1
	sparkle.LightInfluence = 0
	sparkle.Parent = core

	-- Crown (Globe-ception): gold band, five spikes with glowing tips, an ice-blue gem.
	if state.crown then
		local top = s * 0.5 + 0.12
		add(
			fxPart(Enum.PartType.Cylinder, Vector3.new(0.28, 0.95, 0.95), COLORS.Gold, Enum.Material.Metal),
			CFrame.new(0, top, 0) * UP_CYL
		).Reflectance =
			0.3
		for i = 1, 5 do
			local a = i * math.pi * 2 / 5
			local x, z = math.cos(a) * 0.38, math.sin(a) * 0.38
			add(
				fxPart(Enum.PartType.Block, Vector3.new(0.14, 0.36, 0.14), COLORS.Gold, Enum.Material.Metal),
				CFrame.new(x, top + 0.3, z)
			)
			add(
				fxPart(Enum.PartType.Ball, Vector3.one * 0.16, Color3.fromHex("#FFF3B0"), Enum.Material.Neon),
				CFrame.new(x, top + 0.52, z)
			)
		end
		add(
			fxPart(Enum.PartType.Ball, Vector3.one * 0.2, Color3.fromHex("#5CC2FF"), Enum.Material.Neon),
			CFrame.new(0, top, -0.47)
		)
	end

	-- One orbiting color ring per Cosmic ornament.
	local rings = {}
	for i = 1, math.clamp(state.rings, 0, #RING_COLORS) do
		local ringParts = {}
		for _ = 1, 8 do
			local ball = fxPart(Enum.PartType.Ball, Vector3.one * 0.22, RING_COLORS[i], Enum.Material.Neon)
			ball.Parent = model
			table.insert(ringParts, ball)
		end
		table.insert(rings, {
			parts = ringParts,
			tilt = CFrame.Angles(math.rad(25 + i * 30), math.rad(i * 60), 0),
			speed = (1.4 + i * 0.35) * (if i % 2 == 0 then -1 else 1),
			radius = FX.GlobeRingRadius + (i - 1) * 0.3,
		})
	end

	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = INK
	outline.OutlineTransparency = 0
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Adornee = model
	outline.Parent = model

	model.Parent = fxFolder
	return {
		owner = owner,
		state = state,
		model = model,
		staticParts = parts,
		staticOffsets = offsets,
		rings = rings,
		phase = math.random() * 6,
	}
end

local function readGlobeState(p: Player): GlobeState
	local owned = p:GetAttribute(ATTR.GoldenGlobe) == true
	local rings = tonumber(p:GetAttribute(ATTR.Rings)) or 0
	local crown = p:GetAttribute(ATTR.Crown) == true
	if p == player then
		if DataController.Get("GoldenGlobe") == true then
			owned = true
		end
		local shelf = DataController.Get("Shelf")
		if type(shelf) == "table" then
			local cosmics = 0
			for id, count in shelf do
				local o = Ornaments.ById[id]
				if o and o.Tier == "Cosmic" and (tonumber(count) or 0) > 0 then
					cosmics += 1
				end
			end
			rings = math.max(rings, cosmics)
			crown = crown or (tonumber(shelf.GlobeCeption) or 0) > 0
		end
	end
	local ready = if p == player
		then DataController.Get("GoldenGlobe") ~= nil
		else os.clock() - (watchedAt[p] or os.clock()) > OTHER_PLAYER_SETTLE
	return { owned = owned, rings = rings, crown = crown, ready = ready }
end

-- The loudest moment in the game: a pillar of gold, three rings, confetti, a gold sky and fanfare.
local function goldenGlobeEarned(p: Player)
	local root = rootOf(p)
	if not root then
		return
	end
	local pos = root.Position
	local feet = pos - Vector3.new(0, 2.5, 0)
	SoundController.Play("Fanfare")
	lightBeam(feet, ColorSequence.new(Color3.fromHex("#FFF3B0"), COLORS.Gold), 220, 10, 5)
	for i = 0, 2 do
		task.delay(i * 0.25, function()
			shockwave(feet, if i == 1 then Color3.new(1, 1, 1) else COLORS.Gold, 40 + i * 15, 0.9)
		end)
	end
	for i = 0, 4 do
		task.delay(i * 0.2, function()
			FxController.Confetti(pos + Vector3.new(0, 3, 0), CONFETTI[i + 1])
			burst(pos + Vector3.new(0, 4, 0), {
				texture = TEX.Fire,
				color = ColorSequence.new(Color3.fromHex("#FFE066"), Color3.fromRGB(255, 140, 40)),
				count = 25,
				size = seq(0.8, 0),
				speed = NumberRange.new(12, 24),
				lifetime = NumberRange.new(0.8, 1.4),
				light = 1,
			})
		end)
	end
	auroraSky(5, ColorSequence.new(Color3.fromHex("#FFF3B0"), COLORS.Gold))
	tint(Color3.fromRGB(255, 240, 200), 0.3, 0.3, 2.5, 1.5)
	if p == player then
		ShakeController.Jolt(0.8)
		slowMo(1)
	end
end

local function refreshGlobe(p: Player)
	if not p.Parent then
		return
	end
	local state = readGlobeState(p)
	local prev = seenState[p]
	seenState[p] = state
	local existing = globes[p]
	if
		existing
		and existing.state.owned == state.owned
		and existing.state.rings == state.rings
		and existing.state.crown == state.crown
	then
		return
	end
	if existing then
		existing.model:Destroy()
		globes[p] = nil
	end
	if state.owned then
		globes[p] = buildGlobe(p, state)
		if prev and prev.ready and not prev.owned then
			goldenGlobeEarned(p)
		end
	end
end

local function updateGlobes(t: number)
	local camera = workspace.CurrentCamera
	local camPos = if camera then camera.CFrame.Position else Vector3.zero
	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	for p, g in globes do
		local char = p.Character
		local head = char and char:FindFirstChild("Head") :: BasePart?
		if not head or (head.Position - camPos).Magnitude > FX.GlobeCullDistance then
			if g.model.Parent then
				g.model.Parent = nil
			end
			continue
		end
		if g.model.Parent ~= fxFolder then
			g.model.Parent = fxFolder
		end
		local bob = math.sin(t * 2 + g.phase) * FX.GlobeBobStuds
		local center = CFrame.new(head.Position + Vector3.new(0, FX.GlobeHeight + bob, 0))
		local pivot = center * CFrame.Angles(0, (t / FX.GlobeSpinSeconds) * math.pi * 2, 0)
		for i, part in g.staticParts do
			table.insert(parts, part)
			table.insert(cframes, pivot * g.staticOffsets[i])
		end
		for _, ring in g.rings do
			local n = #ring.parts
			for i, ball in ring.parts do
				local a = t * ring.speed + i * (math.pi * 2 / n)
				table.insert(parts, ball)
				table.insert(
					cframes,
					center * ring.tilt * CFrame.new(math.cos(a) * ring.radius, 0, math.sin(a) * ring.radius)
				)
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- ============================================================ Frost Trail VIP

local function applyFrostTrail(p: Player)
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local existing = root:FindFirstChild("FrostTrailFx")
	local on = p:GetAttribute(ATTR.FrostTrail) == true
	if not on then
		if existing then
			existing:Destroy()
		end
		return
	end
	if existing then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "FrostTrailFx"
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.6, 0.5)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -2.4, 0.5)
	a1.Parent = root
	folder.Destroying:Once(function()
		a0:Destroy()
		a1:Destroy()
	end)
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(COLORS.Snow, FLAKE)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = seq(1, 0.2)
	trail.Lifetime = 0.6
	trail.LightEmission = 0.5
	trail.Parent = folder
	local flakes = Instance.new("ParticleEmitter")
	flakes.Texture = TEX.Sparkle
	flakes.Color = ColorSequence.new(COLORS.Snow, FLAKE)
	flakes.Size = seq(0.35, 0)
	flakes.Speed = NumberRange.new(0.5, 1.5)
	flakes.Lifetime = NumberRange.new(0.8, 1.2)
	flakes.Rate = 6 * particleScale
	flakes.Acceleration = Vector3.new(0, -2, 0)
	flakes.LightEmission = 0.6
	flakes.Parent = a1
	folder.Parent = root
end

-- ============================================================ players

local function watchPlayer(p: Player)
	watchedAt[p] = os.clock()
	for _, name in { ATTR.GoldenGlobe, ATTR.Rings, ATTR.Crown } do
		p:GetAttributeChangedSignal(name):Connect(function()
			refreshGlobe(p)
		end)
	end
	p:GetAttributeChangedSignal(ATTR.FrostTrail):Connect(function()
		applyFrostTrail(p)
	end)
	p.CharacterAdded:Connect(function(char)
		char:WaitForChild("HumanoidRootPart", 10)
		applyFrostTrail(p)
	end)
	if p.Character then
		task.spawn(applyFrostTrail, p)
	end
	refreshGlobe(p)
end

-- ============================================================ Studio preview keys

local function studioPreview()
	local tierKeys = {
		[Enum.KeyCode.One] = "Frosty",
		[Enum.KeyCode.Two] = "Sparkly",
		[Enum.KeyCode.Three] = "Glacier",
		[Enum.KeyCode.Four] = "DiamondIce",
		[Enum.KeyCode.Five] = "Aurora",
		[Enum.KeyCode.Six] = "Cosmic",
		[Enum.KeyCode.Seven] = "Secret",
	}
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
			return
		end
		local root = rootOf(player)
		local key = input.KeyCode
		if tierKeys[key] and root then
			FxController.PlayRarity(tierKeys[key], root.Position, player)
		elseif key == Enum.KeyCode.G then
			player:SetAttribute(ATTR.GoldenGlobe, not player:GetAttribute(ATTR.GoldenGlobe))
		elseif key == Enum.KeyCode.R then
			player:SetAttribute(ATTR.Rings, ((tonumber(player:GetAttribute(ATTR.Rings)) or 0) + 1) % 4)
		elseif key == Enum.KeyCode.C then
			player:SetAttribute(ATTR.Crown, not player:GetAttribute(ATTR.Crown))
		elseif key == Enum.KeyCode.E then
			goldenGlobeEarned(player)
		elseif key == Enum.KeyCode.K then
			ShakeController.Preview(false)
		elseif key == Enum.KeyCode.M then
			ShakeController.Preview(true)
		elseif key == Enum.KeyCode.T then
			onTossed(10, false)
		elseif key == Enum.KeyCode.B and root then
			local id = "preview" .. math.random(1e6)
			onTreasureSpawned(id, "Aurora", root.Position + root.CFrame.LookVector * 20)
		end
	end)
end

-- ============================================================ boot

function FxController.Init()
	particleScale = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then FX.MobileParticleScale
		else 1
	fxFolder = Instance.new("Folder")
	fxFolder.Name = "SnowGlobeFx"
	fxFolder.Parent = workspace
	colorCorrection = Instance.new("ColorCorrectionEffect")
	colorCorrection.Name = "SnowGlobeFxTint"
	colorCorrection.Parent = Lighting
end

function FxController.Start()
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		for i = #pulses, 1, -1 do
			local p = pulses[i]
			if not p.beam.Parent then
				table.remove(pulses, i)
				continue
			end
			local k = 1 + math.sin(t * 3 + p.phase) * 0.15
			p.beam.Width0 = p.w0 * k
			p.beam.Width1 = p.w1 * k
		end
		for i = #spinners, 1, -1 do
			local ok, keep = pcall(spinners[i], t, dt)
			if not ok or not keep then
				table.remove(spinners, i)
			end
		end
		updateGlobes(t)
	end)

	local E = Remotes.Events
	Remotes.Event(E.HoldSpotsChanged).OnClientEvent:Connect(onHoldSpotsChanged)
	Remotes.Event(E.TreasureSpawned).OnClientEvent:Connect(onTreasureSpawned)
	Remotes.Event(E.TreasureClaimed).OnClientEvent:Connect(onTreasureClaimed)
	Remotes.Event(E.GiftOpened).OnClientEvent:Connect(onGiftOpened)
	Remotes.Event(E.Tossed).OnClientEvent:Connect(onTossed)
	Remotes.Event(E.ShakeSurvived).OnClientEvent:Connect(onSurvived)
	Remotes.Event(E.Banner).OnClientEvent:Connect(onBanner)

	-- The satchel may arrive as "Satchel" (DataChanged) or "Session.Satchel" (GetData snapshot).
	DataController.OnChanged("Satchel", onSatchel)
	DataController.OnChanged("Session.Satchel", onSatchel)
	for _, key in { "GoldenGlobe", "Shelf" } do
		DataController.OnChanged(key, function()
			refreshGlobe(player)
		end)
	end

	for _, p in Players:GetPlayers() do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	Players.PlayerRemoving:Connect(function(p)
		local g = globes[p]
		if g then
			g.model:Destroy()
		end
		globes[p] = nil
		seenState[p] = nil
		watchedAt[p] = nil
	end)

	if RunService:IsStudio() then
		studioPreview()
	end
end

return FxController
