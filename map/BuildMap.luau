--!nocheck
-- Builds the whole Survive the Snow Globe map in the open Studio place (edit mode).
-- Run it through the Studio MCP (execute_luau, Edit). It is safe to re-run: it deletes Workspace.Map first.
-- Not synced by Rojo (the map lives in the place); kept here so the map can be rebuilt or tweaked from code.
--
-- Top-down plan (north = -Z, floor top at Y = 0, glass wall radius 80):
--   South half  = Snowy Village: spawn (south), main street north to the clock-tower plaza,
--                 Toy Shop (west), leaderboards (east), 9 hold spots.
--   North-west  = Candy Cane Forest, gate at (-40, -15).
--   North-east  = Santa's Workshop, gate at (40, -15).
--   The giant kid leans on the table to the north, so the first view from spawn shows the face.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local Tags = {
	HoldSpot = "HoldSpot",
	SnowflakeSpawn = "SnowflakeSpawn",
	TreasureSpawn = "TreasureSpawn",
	TossLanding = "TossLanding",
	ToyShop = "ToyShop",
	AreaGate = "AreaGate",
	PlayerSpawn = "PlayerSpawn",
	Leaderboard = "Leaderboard",
}

local C = {
	Snow = Color3.fromRGB(245, 250, 255),
	SnowShade = Color3.fromRGB(214, 232, 250),
	Sky = Color3.fromRGB(70, 160, 255),
	Candy = Color3.fromRGB(255, 77, 109),
	CandyDark = Color3.fromRGB(205, 40, 70),
	Gold = Color3.fromRGB(255, 196, 41),
	Pine = Color3.fromRGB(46, 184, 114),
	PineDark = Color3.fromRGB(30, 140, 90),
	Ink = Color3.fromRGB(28, 32, 58),
	Mint = Color3.fromRGB(80, 230, 180),
	Wood = Color3.fromRGB(150, 96, 60),
	WoodLight = Color3.fromRGB(214, 160, 100),
	Path = Color3.fromRGB(196, 214, 236),
	Window = Color3.fromRGB(255, 214, 120),
	Skin = Color3.fromRGB(255, 214, 180),
	Cheek = Color3.fromRGB(255, 140, 160),
	Pink = Color3.fromRGB(255, 170, 210),
	Lilac = Color3.fromRGB(190, 150, 255),
	Teal = Color3.fromRGB(60, 200, 210),
}

local FONT = Enum.Font.FredokaOne
local R = 80 -- glass wall radius (studs)

local old = workspace:FindFirstChild("Map")
if old then
	old:Destroy()
end
for _, name in { "Baseplate", "SpawnLocation" } do
	local inst = workspace:FindFirstChild(name)
	if inst then
		inst:Destroy()
	end
end

local Map = Instance.new("Model")
Map.Name = "Map"
Map.Parent = workspace

local function folder(name: string, parent: Instance?): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent or Map
	return f
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	props: { [string]: any }?
)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in props do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

local function ball(parent, name, size, pos, color, props)
	local p = part(parent, name, size, CFrame.new(pos), color, props)
	if size.X == size.Y and size.Y == size.Z then
		p.Shape = Enum.PartType.Ball
	else
		-- Ball parts are always round; squashed balls use a sphere mesh (box collision).
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	return p
end

-- Vertical cylinder standing on (x, baseY, z).
local function cyl(parent, name, diameter, height, x, baseY, z, color, props)
	local p = part(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		CFrame.new(x, baseY + height / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		props
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ghost(p: BasePart)
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	return p
end

local function invisibleWall(parent, size, cf)
	local p = part(parent, "Blocker", size, cf, C.Snow)
	p.Transparency = 1
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

local function sign(
	p: BasePart,
	face: Enum.NormalId,
	lines: { { text: string, color: Color3, size: number } },
	bg: Color3?
)
	local g = Instance.new("SurfaceGui")
	g.Face = face
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 40
	g.LightInfluence = 0
	g.Parent = p
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = bg or C.Snow
	frame.BackgroundTransparency = if bg then 0 else 1
	frame.Parent = g
	local layout = Instance.new("UIListLayout")
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = frame
	for i, line in lines do
		local l = Instance.new("TextLabel")
		l.LayoutOrder = i
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(0.94, line.size)
		l.Font = FONT
		l.Text = line.text
		l.TextScaled = true
		l.TextColor3 = line.color
		l.Parent = frame
		local s = Instance.new("UIStroke")
		s.Color = C.Ink
		s.Thickness = 6
		s.Parent = l
	end
	return g
end

local function tag(inst: Instance, tagName: string, areaId: string?)
	CollectionService:AddTag(inst, tagName)
	if areaId then
		inst:SetAttribute("AreaId", areaId)
	end
end

---------------------------------------------------------------------------
-- 1. Globe: floor, wooden base, glass, wall, table
---------------------------------------------------------------------------
local globe = folder("Globe")
cyl(globe, "Floor", R * 2 + 6, 4, 0, -4, 0, C.Snow, { Material = Enum.Material.Snow })
cyl(globe, "Base", R * 2 + 16, 26, 0, -30, 0, C.CandyDark)
cyl(globe, "BaseTrimTop", R * 2 + 19, 3, 0, -5, 0, C.Gold, { Material = Enum.Material.Neon, Reflectance = 0 })
cyl(globe, "BaseTrimBottom", R * 2 + 22, 4, 0, -31, 0, C.Gold)
for i = 0, 11 do -- gold studs around the base
	local a = i / 12 * math.pi * 2
	ball(
		globe,
		"BaseStud",
		Vector3.new(7, 7, 7),
		Vector3.new(math.cos(a) * (R + 8), -17, math.sin(a) * (R + 8)),
		C.Gold
	)
end
local glass = ball(
	globe,
	"Glass",
	Vector3.new(R * 2 + 14, R * 2 + 14, R * 2 + 14),
	Vector3.new(0, 18, 0),
	Color3.fromRGB(205, 235, 255),
	{
		Transparency = 0.86,
		Reflectance = 0.25,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	}
)
glass.Material = Enum.Material.Glass
-- Collision ring just inside the glass (players can't walk off the floor).
local SEGMENTS = 48
for i = 0, SEGMENTS - 1 do
	local a = (i + 0.5) / SEGMENTS * math.pi * 2
	local w = 2 * math.pi * R / SEGMENTS + 1
	invisibleWall(
		globe,
		Vector3.new(w, 90, 3),
		CFrame.new(math.cos(a) * (R + 1.5), 45, math.sin(a) * (R + 1.5))
			* CFrame.Angles(0, -a + math.pi / 2, 0)
	)
end
-- Snowbank lip around the edge so the wall reads as an edge, not an invisible wall.
for i = 0, 35 do
	local a = i / 36 * math.pi * 2
	ball(
		globe,
		"Snowbank",
		Vector3.new(16, 6, 16),
		Vector3.new(math.cos(a) * (R - 1), 0, math.sin(a) * (R - 1)),
		C.Snow,
		{ Material = Enum.Material.Snow, CanCollide = false }
	)
end
-- Giant table the globe sits on.
part(
	globe,
	"Table",
	Vector3.new(700, 6, 400),
	CFrame.new(0, -34, 0),
	C.WoodLight,
	{ Material = Enum.Material.WoodPlanks }
)
part(
	globe,
	"Tablecloth",
	Vector3.new(300, 0.4, 300),
	CFrame.new(0, -30.8, 0),
	Color3.fromRGB(60, 130, 230),
	{ Material = Enum.Material.Fabric }
)
-- Ambient snowfall inside the globe.
local snowSource = ghost(part(globe, "Snowfall", Vector3.new(R * 2, 1, R * 2), CFrame.new(0, 80, 0), C.Snow))
local snow = Instance.new("ParticleEmitter")
snow.Name = "Snow"
snow.Texture = "rbxasset://textures/particles/sparkles_main.dds"
snow.Color = ColorSequence.new(Color3.new(1, 1, 1))
snow.Size = NumberSequence.new(0.35)
snow.Rate = 40
snow.Lifetime = NumberRange.new(12, 16)
snow.Speed = NumberRange.new(5, 7)
snow.SpreadAngle = Vector2.new(15, 15)
snow.EmissionDirection = Enum.NormalId.Bottom
snow.LightInfluence = 0.3
snow.Parent = snowSource
task.wait()

---------------------------------------------------------------------------
-- 2. Props (shared builders)
---------------------------------------------------------------------------
local village = folder("Village")
local forest = folder("Forest")
local workshop = folder("Workshop")
local gameplay = folder("Gameplay")

local function lamppost(parent, x, z, areaId, poleColor, glowColor)
	local m = Instance.new("Model")
	m.Name = "Lamppost"
	m.Parent = parent
	cyl(m, "Foot", 4, 1.2, x, 0, z, C.Ink)
	local pole = part(m, "Pole", Vector3.new(1.6, 14, 1.6), CFrame.new(x, 7, z), poleColor)
	part(m, "Arm", Vector3.new(1, 1, 1), CFrame.new(x, 14.5, z), C.Ink)
	local lamp = ball(
		m,
		"Lamp",
		Vector3.new(3.6, 3.6, 3.6),
		Vector3.new(x, 16.4, z),
		glowColor,
		{ Material = Enum.Material.Neon }
	)
	local light = Instance.new("PointLight")
	light.Color = glowColor
	light.Range = 18
	light.Brightness = 1.2
	light.Parent = lamp
	cyl(m, "Cap", 4.4, 1, x, 18, z, C.Ink)
	ball(m, "CapSnow", Vector3.new(4.4, 1.6, 4.4), Vector3.new(x, 19.2, z), C.Snow)
	tag(pole, Tags.HoldSpot, areaId)
	pole.Name = "HoldSpot_Lamppost"
	return pole
end

local function pineTree(parent, x, z, scale, holdArea)
	local m = Instance.new("Model")
	m.Name = "PineTree"
	m.Parent = parent
	local s = scale
	local trunk = part(m, "Trunk", Vector3.new(2.6 * s, 6 * s, 2.6 * s), CFrame.new(x, 3 * s, z), C.Wood)
	local tiers = { { 13, 4, 5 }, { 10, 3.6, 8.6 }, { 7, 3.2, 11.8 }, { 4, 2.6, 14.6 } }
	for i, t in tiers do
		local d, h, y = t[1] * s, t[2] * s, t[3] * s
		cyl(m, "Tier" .. i, d, h, x, y, z, if i % 2 == 0 then C.PineDark else C.Pine)
		cyl(m, "TierSnow" .. i, d * 0.75, 0.6 * s, x, y + h, z, C.Snow)
	end
	ball(
		m,
		"Star",
		Vector3.new(2.2, 2.2, 2.2) * s,
		Vector3.new(x, 18 * s, z),
		C.Gold,
		{ Material = Enum.Material.Neon }
	)
	if holdArea then
		tag(trunk, Tags.HoldSpot, holdArea)
		trunk.Name = "HoldSpot_Tree"
	end
	return trunk
end

local function candyCane(parent, x, z, height, holdArea, rotY)
	local m = Instance.new("Model")
	m.Name = "CandyCane"
	m.Parent = parent
	local w = 3
	local stem = part(m, "Stem", Vector3.new(w, height, w), CFrame.new(x, height / 2, z), C.Snow)
	for y = 1.5, height - 1, 3 do
		part(
			m,
			"Stripe",
			Vector3.new(w + 0.2, 1.2, w + 0.2),
			CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(12)),
			C.Candy,
			{ CanCollide = false }
		)
	end
	-- Hook: an arc of short segments over the top, each turned along the curve, then a short drop.
	local hookR = math.max(3.6, height * 0.22)
	local top = CFrame.new(x, height, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	local steps = 10
	local segLen = math.pi * hookR / steps
	for i = 0, steps - 1 do
		local a = (i + 0.5) / steps * math.pi
		local pos = top * CFrame.new(hookR - math.cos(a) * hookR, math.sin(a) * hookR, 0)
		part(
			m,
			"Hook",
			Vector3.new(w * 0.95, segLen + 0.5, w * 0.95),
			pos * CFrame.Angles(0, 0, -a),
			if i % 2 == 0 then C.Candy else C.Snow,
			{ CanCollide = false }
		)
	end
	part(
		m,
		"HookEnd",
		Vector3.new(w * 0.95, 2, w * 0.95),
		top * CFrame.new(2 * hookR, -1, 0),
		C.Candy,
		{ CanCollide = false }
	)
	if holdArea then
		tag(stem, Tags.HoldSpot, holdArea)
		stem.Name = "HoldSpot_CandyCane"
	end
	return stem
end

local function giftBox(parent, x, z, size, color, ribbon, holdArea, rotY)
	local m = Instance.new("Model")
	m.Name = "Gift"
	m.Parent = parent
	local cf = CFrame.new(x, size / 2, z) * CFrame.Angles(0, math.rad(rotY or 0), 0)
	local box = part(m, "Box", Vector3.new(size, size, size), cf, color)
	local rw = size * 0.18
	part(m, "RibbonA", Vector3.new(rw, size + 0.1, size + 0.1), cf, ribbon, { CanCollide = false })
	part(m, "RibbonB", Vector3.new(size + 0.1, size + 0.1, rw), cf, ribbon, { CanCollide = false })
	ball(
		m,
		"BowL",
		Vector3.new(size * 0.35, size * 0.25, size * 0.25),
		(cf * CFrame.new(-size * 0.17, size / 2 + size * 0.1, 0)).Position,
		ribbon,
		{ CanCollide = false }
	)
	ball(
		m,
		"BowR",
		Vector3.new(size * 0.35, size * 0.25, size * 0.25),
		(cf * CFrame.new(size * 0.17, size / 2 + size * 0.1, 0)).Position,
		ribbon,
		{ CanCollide = false }
	)
	if holdArea then
		tag(box, Tags.HoldSpot, holdArea)
		box.Name = "HoldSpot_Gift"
	end
	return box
end

local function house(parent, x, z, w, d, wallColor, roofColor, faceDir)
	-- faceDir: unit Vector3 the door faces (flat).
	local m = Instance.new("Model")
	m.Name = "House"
	m.Parent = parent
	local h = 10
	local cf = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x, 0, z) + faceDir) -- -Z local = front
	part(m, "Walls", Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wallColor)
	-- Roof: two wedges meeting at a ridge along local X.
	local rh = 6
	local roofL = part(
		m,
		"RoofFront",
		Vector3.new(w + 2, rh, d / 2 + 1),
		cf * CFrame.new(0, h + rh / 2, -(d / 4 + 0.5)),
		roofColor
	)
	roofL.Shape = Enum.PartType.Wedge
	local roofR = part(
		m,
		"RoofBack",
		Vector3.new(w + 2, rh, d / 2 + 1),
		cf * CFrame.new(0, h + rh / 2, d / 4 + 0.5) * CFrame.Angles(0, math.pi, 0),
		roofColor
	)
	roofR.Shape = Enum.PartType.Wedge
	part(m, "RoofSnow", Vector3.new(w + 2.4, 0.8, 2.2), cf * CFrame.new(0, h + rh + 0.2, 0), C.Snow)
	part(m, "Chimney", Vector3.new(2.4, 6, 2.4), cf * CFrame.new(w / 4, h + rh, d / 5), C.CandyDark)
	part(m, "ChimneySnow", Vector3.new(3, 0.8, 3), cf * CFrame.new(w / 4, h + rh + 3.2, d / 5), C.Snow)
	part(m, "Door", Vector3.new(3.4, 6, 0.4), cf * CFrame.new(0, 3, -d / 2 - 0.2), C.Wood)
	ball(m, "Knob", Vector3.new(0.6, 0.6, 0.6), (cf * CFrame.new(1.1, 3, -d / 2 - 0.5)).Position, C.Gold)
	for _, sx in { -w / 2 + 2.6, w / 2 - 2.6 } do
		part(
			m,
			"Window",
			Vector3.new(2.6, 2.6, 0.3),
			cf * CFrame.new(sx, 6, -d / 2 - 0.15),
			C.Window,
			{ Material = Enum.Material.Neon }
		)
		part(m, "Sill", Vector3.new(3.2, 0.5, 0.8), cf * CFrame.new(sx, 4.5, -d / 2 - 0.3), C.Snow)
	end
	-- Wreath on the door.
	ball(m, "Wreath", Vector3.new(1.8, 1.8, 0.5), (cf * CFrame.new(0, 5, -d / 2 - 0.5)).Position, C.Pine)
	return m
end

local function snowman(parent, x, z, faceDir)
	local m = Instance.new("Model")
	m.Name = "Snowman"
	m.Parent = parent
	local cf = CFrame.lookAt(Vector3.new(x, 0, z), Vector3.new(x, 0, z) + faceDir)
	ball(m, "Bottom", Vector3.new(6, 6, 6), Vector3.new(x, 2.6, z), C.Snow, { Material = Enum.Material.Snow })
	ball(
		m,
		"Middle",
		Vector3.new(4.4, 4.4, 4.4),
		Vector3.new(x, 6.8, z),
		C.Snow,
		{ Material = Enum.Material.Snow }
	)
	ball(
		m,
		"Head",
		Vector3.new(3.2, 3.2, 3.2),
		Vector3.new(x, 9.9, z),
		C.Snow,
		{ Material = Enum.Material.Snow }
	)
	for _, ex in { -0.6, 0.6 } do
		ball(m, "Eye", Vector3.new(0.5, 0.5, 0.5), (cf * CFrame.new(ex, 10.3, -1.45)).Position, C.Ink)
	end
	local nose = part(
		m,
		"Nose",
		Vector3.new(0.5, 0.5, 1.6),
		cf * CFrame.new(0, 9.8, -1.9),
		Color3.fromRGB(255, 140, 40)
	)
	nose.Shape = Enum.PartType.Cylinder
	nose.Size = Vector3.new(1.6, 0.5, 0.5)
	nose.CFrame = cf * CFrame.new(0, 9.8, -2) * CFrame.Angles(0, math.rad(90), 0)
	cyl(m, "Scarf", 3.9, 0.9, x, 8.1, z, C.Candy)
	part(
		m,
		"ScarfTail",
		Vector3.new(0.9, 2.2, 0.3),
		cf * CFrame.new(0.9, 7.6, -1.9) * CFrame.Angles(0, 0, math.rad(-10)),
		C.Candy
	)
	cyl(m, "HatBrim", 3.6, 0.3, x, 11.3, z, C.Ink)
	cyl(m, "Hat", 2.4, 2.2, x, 11.5, z, C.Ink)
	return m
end

local function path(parent, from: Vector2, to: Vector2, width: number)
	local a = Vector3.new(from.X, 0.06, from.Y)
	local b = Vector3.new(to.X, 0.06, to.Y)
	local len = (b - a).Magnitude
	local p = part(
		parent,
		"Path",
		Vector3.new(width, 0.12, len),
		CFrame.lookAt((a + b) / 2, b),
		C.Path,
		{ CanCollide = false }
	)
	-- Rounded ends.
	cyl(parent, "PathEnd", width, 0.12, a.X, 0, a.Z, C.Path, { CanCollide = false })
	cyl(parent, "PathEnd", width, 0.12, b.X, 0, b.Z, C.Path, { CanCollide = false })
	return p
end

local function region(parent, tagName, areaId, x0, x1, z0, z1)
	local p = ghost(
		part(
			parent,
			tagName .. "_" .. areaId,
			Vector3.new(x1 - x0, 1, z1 - z0),
			CFrame.new((x0 + x1) / 2, -0.5, (z0 + z1) / 2),
			C.Mint
		)
	)
	tag(p, tagName, areaId)
	return p
end

---------------------------------------------------------------------------
-- 3. Snowy Village (south half)
---------------------------------------------------------------------------
-- Streets
path(village, Vector2.new(0, 60), Vector2.new(0, 8), 10) -- main street: spawn -> plaza
path(village, Vector2.new(-60, 8), Vector2.new(60, 8), 8) -- cross street
path(village, Vector2.new(-14, 0), Vector2.new(-40, -12), 8) -- to Forest gate
path(village, Vector2.new(14, 0), Vector2.new(40, -12), 8) -- to Workshop gate
path(village, Vector2.new(-6, 26), Vector2.new(-34, 26), 7) -- to Toy Shop
path(village, Vector2.new(6, 30), Vector2.new(44, 30), 7) -- to leaderboards
cyl(village, "Plaza", 30, 0.16, 0, 0, 8, C.Path, { CanCollide = false })
cyl(village, "PlazaRing", 31.5, 0.12, 0, 0, 8, C.Sky, { CanCollide = false })

-- Spawn (south, facing north up the main street toward the clock tower, gates and the giant kid)
local spawn = Instance.new("SpawnLocation")
spawn.Name = "PlayerSpawn"
spawn.Anchored = true
spawn.Size = Vector3.new(12, 1, 12)
spawn.CFrame = CFrame.new(0, -0.45, 60) * CFrame.Angles(0, 0, 0)
spawn.Transparency = 1
spawn.CanQuery = false
spawn.Neutral = true
spawn.Duration = 0
spawn.Parent = gameplay
tag(spawn, Tags.PlayerSpawn)
cyl(village, "SpawnPad", 14, 0.3, 0, 0, 60, C.Sky, { CanCollide = false })
cyl(village, "SpawnPadInner", 10, 0.34, 0, 0, 60, C.Snow, { CanCollide = false })
for i = 0, 5 do -- snowflake arms on the pad
	local a = i / 6 * math.pi
	part(
		village,
		"SpawnFlake",
		Vector3.new(8, 0.38, 0.9),
		CFrame.new(0, 0.2, 60) * CFrame.Angles(0, a, 0),
		C.Sky,
		{ CanCollide = false }
	)
end

-- Clock tower (centre hold spot)
do
	local m = Instance.new("Model")
	m.Name = "ClockTower"
	m.Parent = village
	cyl(m, "Step", 13, 1, 0, 0, 8, C.SnowShade)
	local body = part(m, "Body", Vector3.new(8, 22, 8), CFrame.new(0, 11, 8), C.Candy)
	tag(body, Tags.HoldSpot, "Village")
	body.Name = "HoldSpot_ClockTower"
	for _, off in
		{ Vector3.new(4.2, 0, 0), Vector3.new(-4.2, 0, 0), Vector3.new(0, 0, 4.2), Vector3.new(0, 0, -4.2) }
	do
		local face = cyl(m, "ClockFace", 6, 0.4, 0, 0, 0, C.Snow)
		face.CFrame = CFrame.lookAt(Vector3.new(0, 17, 8) + off, Vector3.new(0, 17, 8) + off * 2)
			* CFrame.Angles(0, math.rad(90), 0)
		local rim = cyl(m, "ClockRim", 6.8, 0.3, 0, 0, 0, C.Gold)
		rim.CFrame = CFrame.lookAt(Vector3.new(0, 17, 8) + off * 0.98, Vector3.new(0, 17, 8) + off * 2)
			* CFrame.Angles(0, math.rad(90), 0)
		part(
			m,
			"Hand",
			Vector3.new(0.4, 2.4, 0.2),
			CFrame.lookAt(Vector3.new(0, 17, 8) + off * 1.06, Vector3.new(0, 17, 8) + off * 2)
				* CFrame.new(0, 1, 0),
			C.Ink
		)
		part(
			m,
			"Hand",
			Vector3.new(1.8, 0.4, 0.2),
			CFrame.lookAt(Vector3.new(0, 17, 8) + off * 1.06, Vector3.new(0, 17, 8) + off * 2)
				* CFrame.new(0.8, 0, 0),
			C.Ink
		)
	end
	part(m, "Ledge", Vector3.new(9.4, 1, 9.4), CFrame.new(0, 22.5, 8), C.Gold)
	ball(m, "Roof", Vector3.new(9, 7, 9), Vector3.new(0, 26.5, 8), C.Sky)
	ball(
		m,
		"Top",
		Vector3.new(2.4, 2.4, 2.4),
		Vector3.new(0, 31, 8),
		C.Gold,
		{ Material = Enum.Material.Neon }
	)
	part(m, "Band", Vector3.new(8.3, 1, 8.3), CFrame.new(0, 4, 8), C.Snow)
	part(m, "Band", Vector3.new(8.3, 1, 8.3), CFrame.new(0, 12, 8), C.Snow)
end

-- Village hold spots around the plaza and streets (all within ~60 studs of the plaza)
lamppost(village, -9, 40, "Village", C.Ink, C.Window)
lamppost(village, 9, 40, "Village", C.Ink, C.Window)
lamppost(village, -32, 14, "Village", C.Ink, C.Window)
lamppost(village, 32, 14, "Village", C.Ink, C.Window)
pineTree(village, -62, 18, 1.2, "Village")
pineTree(village, 62, 18, 1.2, "Village")
candyCane(village, -24, -6, 16, "Village", 0)
giftBox(village, 50, -4, 8, C.Sky, C.Gold, "Village", 20)

-- Houses beside the spawn and decoration
house(village, -30, 56, 16, 12, Color3.fromRGB(255, 236, 200), C.Candy, Vector3.new(1, 0, -0.4).Unit)
house(village, 30, 56, 16, 12, Color3.fromRGB(205, 240, 255), C.Pine, Vector3.new(-1, 0, -0.4).Unit)
snowman(village, -16, 52, Vector3.new(0.4, 0, -1).Unit)
pineTree(village, -48, 44, 0.8)
pineTree(village, 48, 46, 0.8)
pineTree(village, -14, 70, 0.7)
pineTree(village, 16, 70, 0.7)
giftBox(village, -40, 46, 3, C.Pine, C.Candy, nil, 15)
giftBox(village, -37, 49, 2.2, C.Gold, C.Candy, nil, -10)
giftBox(village, 22, 46, 2.6, C.Candy, C.Snow, nil, 30)

-- Toy Shop (west): building + glowing sell pad (tagged ToyShop) at the door
do
	local m = Instance.new("Model")
	m.Name = "ToyShop"
	m.Parent = village
	local cx, cz = -52, 26
	local w, d, h = 14, 20, 12 -- door faces east (+X)
	part(m, "Walls", Vector3.new(w, h, d), CFrame.new(cx, h / 2, cz), Color3.fromRGB(255, 225, 120))
	part(m, "Stripe", Vector3.new(w + 0.2, 1.2, d + 0.2), CFrame.new(cx, 1.6, cz), C.Candy)
	-- Striped awning over the door
	for i = 0, 6 do
		local z = cz - 7 + i * (14 / 6)
		local wdg = part(
			m,
			"Awning",
			Vector3.new(14 / 6 + 0.05, 2, 4),
			CFrame.new(cx + w / 2 + 2, 9, z) * CFrame.Angles(0, math.rad(-90), 0),
			if i % 2 == 0 then C.Candy else C.Snow
		)
		wdg.Shape = Enum.PartType.Wedge
	end
	part(m, "Roof", Vector3.new(w + 2, 1.6, d + 2), CFrame.new(cx, h + 0.8, cz), C.Candy)
	part(m, "RoofSnow", Vector3.new(w + 2.4, 0.9, d + 2.4), CFrame.new(cx, h + 2, cz), C.Snow)
	local board =
		part(m, "SignBoard", Vector3.new(1, 5, 16), CFrame.new(cx + w / 2 + 0.6, h + 4.4, cz), C.Sky)
	sign(
		board,
		Enum.NormalId.Right,
		{
			{ text = "TOY SHOP", color = C.Gold, size = 0.62 },
			{ text = "SELL SNOWFLAKES", color = C.Snow, size = 0.3 },
		},
		C.Sky
	)
	part(m, "Door", Vector3.new(0.4, 7, 5), CFrame.new(cx + w / 2 + 0.2, 3.5, cz), C.Wood)
	for _, oz in { -6.5, 6.5 } do
		part(
			m,
			"Window",
			Vector3.new(0.3, 4, 4),
			CFrame.new(cx + w / 2 + 0.15, 6, cz + oz),
			C.Window,
			{ Material = Enum.Material.Neon }
		)
	end
	-- Big teddy-bear-ish toy on the roof: a giant wooden toy block stack
	part(
		m,
		"ToyBlockA",
		Vector3.new(4, 4, 4),
		CFrame.new(cx - 2, h + 4.5, cz - 4) * CFrame.Angles(0, 0.3, 0),
		C.Sky
	)
	part(
		m,
		"ToyBlockB",
		Vector3.new(4, 4, 4),
		CFrame.new(cx - 2, h + 4.5, cz + 1) * CFrame.Angles(0, -0.2, 0),
		C.Pine
	)
	part(
		m,
		"ToyBlockC",
		Vector3.new(4, 4, 4),
		CFrame.new(cx - 2, h + 8.5, cz - 1.5) * CFrame.Angles(0, 0.5, 0),
		C.Candy
	)

	local pad = part(
		gameplay,
		"ToyShopSellPad",
		Vector3.new(10, 0.4, 12),
		CFrame.new(cx + w / 2 + 6, 0.2, cz),
		C.Mint,
		{ Material = Enum.Material.Neon, CanCollide = false, Transparency = 0.25 }
	)
	tag(pad, Tags.ToyShop, "Village")
	local padSign = part(
		m,
		"PadSign",
		Vector3.new(0.6, 3, 8),
		CFrame.new(cx + w / 2 + 12, 4, cz - 8) * CFrame.Angles(0, math.rad(-30), 0),
		C.Mint
	)
	sign(padSign, Enum.NormalId.Right, { { text = "SELL HERE", color = C.Snow, size = 0.8 } }, C.Mint)
	sign(padSign, Enum.NormalId.Left, { { text = "SELL HERE", color = C.Snow, size = 0.8 } }, C.Mint)
	part(m, "PadSignPost", Vector3.new(0.6, 3, 0.6), CFrame.new(cx + w / 2 + 12, 1.5, cz - 8), C.Ink)
end

-- Leaderboards (east), facing west toward the main street
do
	local m = Instance.new("Model")
	m.Name = "Leaderboards"
	m.Parent = village
	for i, info in { { "RarestFind", 24 }, { "BestStreak", 38 } } do
		local z = info[2]
		local b = part(
			m,
			"Board_" .. info[1],
			Vector3.new(12, 14, 0.8),
			CFrame.new(52, 9, z) * CFrame.Angles(0, math.rad(90), 0),
			C.Ink
		)
		b:SetAttribute("Board", info[1])
		tag(b, Tags.Leaderboard)
		part(
			m,
			"Frame",
			Vector3.new(13, 15, 0.6),
			CFrame.new(52.4, 9, z) * CFrame.Angles(0, math.rad(90), 0),
			if i == 1 then C.Gold else C.Sky
		)
		part(m, "Post", Vector3.new(1, 2.4, 1), CFrame.new(52.4, 1.2, z - 4), C.Ink)
		part(m, "Post", Vector3.new(1, 2.4, 1), CFrame.new(52.4, 1.2, z + 4), C.Ink)
		part(m, "Cap", Vector3.new(2, 1, 14), CFrame.new(52.4, 17, z), C.Snow)
	end
end
task.wait()

---------------------------------------------------------------------------
-- 4. Dividing fences and the two area gates
---------------------------------------------------------------------------
local fences = folder("Fences")
local FENCE_Z = -15
local GATE_W = 12
local function fenceLine(x0, z0, x1, z1)
	local a, b = Vector3.new(x0, 0, z0), Vector3.new(x1, 0, z1)
	local len = (b - a).Magnitude
	local dir = (b - a).Unit
	local cf = CFrame.lookAt((a + b) / 2, b)
	-- Snowbank base + candy rails + white posts
	part(
		fences,
		"Bank",
		Vector3.new(3, 2, len),
		cf * CFrame.new(0, 1, 0),
		C.Snow,
		{ Material = Enum.Material.Snow }
	)
	part(fences, "Rail", Vector3.new(0.6, 0.9, len), cf * CFrame.new(0, 3.6, 0), C.Candy)
	part(fences, "Rail", Vector3.new(0.6, 0.9, len), cf * CFrame.new(0, 5.6, 0), C.Candy)
	local n = math.floor(len / 4)
	for i = 0, n do
		local p = a + dir * (len * i / math.max(n, 1))
		cyl(fences, "Post", 1.1, 6.6, p.X, 0, p.Z, C.Snow)
		ball(fences, "PostTop", Vector3.new(1.3, 1.3, 1.3), p + Vector3.new(0, 6.7, 0), C.Snow)
	end
	invisibleWall(fences, Vector3.new(2, 90, len), cf * CFrame.new(0, 45, 0))
end
local wallEdge = math.sqrt(R * R - FENCE_Z * FENCE_Z) + 2
fenceLine(-wallEdge, FENCE_Z, -40 - GATE_W / 2, FENCE_Z)
fenceLine(-40 + GATE_W / 2, FENCE_Z, 40 - GATE_W / 2, FENCE_Z)
fenceLine(40 + GATE_W / 2, FENCE_Z, wallEdge, FENCE_Z)
fenceLine(0, FENCE_Z, 0, -R - 2) -- Forest | Workshop divider

local function gate(x, areaId, title, price, pillarColor, stripeColor, signColor)
	local m = Instance.new("Model")
	m.Name = "Gate_" .. areaId
	m.Parent = fences
	local half = GATE_W / 2
	for _, sx in { -half - 1, half + 1 } do
		part(m, "Pillar", Vector3.new(2.6, 16, 2.6), CFrame.new(x + sx, 8, FENCE_Z), pillarColor)
		for y = 1.5, 15, 3 do
			part(
				m,
				"PillarStripe",
				Vector3.new(2.8, 1, 2.8),
				CFrame.new(x + sx, y, FENCE_Z) * CFrame.Angles(0, 0, math.rad(10)),
				stripeColor,
				{ CanCollide = false }
			)
		end
		ball(
			m,
			"PillarTop",
			Vector3.new(3.4, 3.4, 3.4),
			Vector3.new(x + sx, 17, FENCE_Z),
			C.Gold,
			{ Material = Enum.Material.Neon }
		)
	end
	local beam = part(m, "SignBoard", Vector3.new(GATE_W + 8, 5, 1.2), CFrame.new(x, 21, FENCE_Z), signColor) -- sits on the pillar tops
	local lines = {
		{ text = title, color = C.Snow, size = 0.5 },
		{ text = price, color = C.Gold, size = 0.38 },
	}
	sign(beam, Enum.NormalId.Back, lines, signColor) -- Back face points +Z (toward the Village)
	sign(beam, Enum.NormalId.Front, { { text = title, color = C.Snow, size = 0.7 } }, signColor)
	-- The gate itself: a magic curtain. Locked players bump into it (ShopService collision groups).
	local curtain = part(m, "Curtain", Vector3.new(GATE_W, 12, 0.6), CFrame.new(x, 6, FENCE_Z), C.Gold, {
		Material = Enum.Material.ForceField,
		Transparency = 0.2,
		CastShadow = false,
	})
	curtain.Color = signColor
	curtain.Name = "AreaGate_" .. areaId
	tag(curtain, Tags.AreaGate, areaId)
	invisibleWall(m, Vector3.new(GATE_W, 78, 2), CFrame.new(x, 12 + 39, FENCE_Z)) -- no jumping over the curtain
	return curtain
end
gate(-40, "Forest", "CANDY CANE FOREST", "2,500 coins", C.Snow, C.Candy, Color3.fromRGB(255, 110, 170))
gate(40, "Workshop", "SANTA'S WORKSHOP", "15,000 coins", C.CandyDark, C.Gold, Color3.fromRGB(40, 170, 110))
task.wait()

---------------------------------------------------------------------------
-- 5. Candy Cane Forest (north-west): pink snow, candy canes, lollipops, gumdrops
---------------------------------------------------------------------------
do
	-- Pink tinted snow, raised a hair above the floor so it doesn't flicker.
	part(
		forest,
		"PinkSnow",
		Vector3.new(R - 1, 0.1, R - 16),
		CFrame.new(-(R - 1) / 2, 0.03, FENCE_Z - (R - 16) / 2),
		Color3.fromRGB(255, 208, 230),
		{ CanCollide = false }
	)

	candyCane(forest, -20, -34, 18, "Forest", 30)
	candyCane(forest, -50, -36, 20, "Forest", 160)
	candyCane(forest, -30, -62, 18, "Forest", 90)
	-- Decoration: small canes, lollipops, gumdrops
	candyCane(forest, -62, -24, 10, nil, 200)
	candyCane(forest, -10, -60, 11, nil, 60)
	candyCane(forest, -44, -56, 9, nil, 120)
	local function lollipop(x, z, color, h)
		cyl(forest, "Stick", 0.8, h, x, 0, z, C.Snow)
		local disc = cyl(forest, "Candy", 6, 1, 0, 0, 0, color)
		disc.CFrame = CFrame.new(x, h + 2.4, z) * CFrame.Angles(0, math.rad(x * 7), 0)
		local swirl = cyl(forest, "Swirl", 3.4, 1.1, 0, 0, 0, C.Snow)
		swirl.CFrame = disc.CFrame
	end
	lollipop(-36, -24, C.Lilac, 7)
	lollipop(-64, -44, C.Teal, 8)
	lollipop(-14, -46, Color3.fromRGB(255, 150, 60), 6)
	lollipop(-54, -64, C.Pink, 7)
	for _, g in
		{
			{ -26, -48, C.Pine },
			{ -40, -44, C.Candy },
			{ -58, -30, C.Gold },
			{ -18, -24, C.Lilac },
			{ -36, -70, C.Teal },
			{ -8, -36, C.Candy },
		}
	do
		ball(
			forest,
			"Gumdrop",
			Vector3.new(3.2, 2.6, 3.2),
			Vector3.new(g[1], 1, g[2]),
			g[3],
			{ Material = Enum.Material.Glass, Transparency = 0.15 }
		)
	end
end
task.wait()

---------------------------------------------------------------------------
-- 6. Santa's Workshop (north-east): wooden floor, workshop hut, toy blocks, gold lamps
---------------------------------------------------------------------------
do
	part(
		workshop,
		"WoodFloor",
		Vector3.new(R - 1, 0.1, R - 16),
		CFrame.new((R - 1) / 2, 0.03, FENCE_Z - (R - 16) / 2),
		Color3.fromRGB(235, 200, 150),
		{ CanCollide = false, Material = Enum.Material.WoodPlanks }
	)
	lamppost(workshop, 22, -32, "Workshop", C.Gold, Color3.fromRGB(255, 120, 120))
	lamppost(workshop, 52, -40, "Workshop", C.Gold, Color3.fromRGB(120, 255, 170))
	giftBox(workshop, 30, -60, 7, C.Candy, C.Gold, "Workshop", 35)

	-- Workshop hut
	local hut =
		house(workshop, 54, -62, 16, 12, Color3.fromRGB(190, 60, 60), C.Pine, Vector3.new(-1, 0, 0.6).Unit)
	hut.Name = "WorkshopHut"
	-- Toy block stacks (ABC blocks)
	for i, b in
		{
			{ 12, -50, C.Sky },
			{ 15, -50, C.Gold },
			{ 13.5, -50, C.Candy, 3 },
			{ 40, -26, C.Pine },
			{ 43, -27, C.Lilac },
			{ 64, -26, C.Teal },
		}
	do
		local y = (b[4] or 0) + 1.5
		part(
			workshop,
			"ToyBlock",
			Vector3.new(3, 3, 3),
			CFrame.new(b[1], y, b[2]) * CFrame.Angles(0, i * 0.4, 0),
			b[3]
		)
	end
	-- Workbench with toys on it
	part(workshop, "Bench", Vector3.new(10, 1, 4), CFrame.new(38, 3.5, -46), C.Wood)
	for _, lx in { -4.4, 4.4 } do
		part(workshop, "BenchLeg", Vector3.new(0.8, 3, 3.4), CFrame.new(38 + lx, 1.5, -46), C.Wood)
	end
	ball(workshop, "ToyBall", Vector3.new(1.6, 1.6, 1.6), Vector3.new(35, 4.8, -46), C.Candy)
	giftBox(workshop, 40, -46, 1.6, C.Sky, C.Gold, nil, 10)
	-- Present pile
	giftBox(workshop, 62, -44, 3, C.Pine, C.Snow, nil, 20)
	giftBox(workshop, 64, -48, 2.4, C.Sky, C.Candy, nil, -15)
	giftBox(workshop, 8, -30, 2.6, C.Gold, C.Candy, nil, 40)
	pineTree(workshop, 10, -68, 0.8)
	-- Toy soldier statue
	do
		local sx, sz = 24, -48
		local s = Instance.new("Model")
		s.Name = "ToySoldier"
		s.Parent = workshop
		cyl(s, "Stand", 5, 0.8, sx, 0, sz, C.Gold)
		for _, lx in { -0.8, 0.8 } do
			part(s, "Leg", Vector3.new(1.3, 4, 1.4), CFrame.new(sx + lx, 2.8, sz), C.Ink)
		end
		part(s, "Coat", Vector3.new(3.4, 4, 2.2), CFrame.new(sx, 6.8, sz), C.Candy)
		part(s, "Belt", Vector3.new(3.5, 0.6, 2.3), CFrame.new(sx, 5.2, sz), C.Snow)
		for _, by in { 6.2, 7.4, 8.4 } do
			ball(s, "Button", Vector3.new(0.5, 0.5, 0.5), Vector3.new(sx, by, sz + 1.15), C.Gold)
		end
		for _, ax in { -2.1, 2.1 } do
			part(s, "Arm", Vector3.new(0.9, 3.6, 1.2), CFrame.new(sx + ax, 7, sz), C.Candy)
		end
		ball(s, "Head", Vector3.new(2.6, 2.6, 2.6), Vector3.new(sx, 10.1, sz), C.Skin)
		ball(s, "Cheek", Vector3.new(0.7, 0.5, 0.3), Vector3.new(sx - 0.7, 9.8, sz + 1.2), C.Cheek)
		ball(s, "Cheek", Vector3.new(0.7, 0.5, 0.3), Vector3.new(sx + 0.7, 9.8, sz + 1.2), C.Cheek)
		cyl(s, "Hat", 2.6, 3.4, sx, 11, sz, C.Ink)
		ball(
			s,
			"Plume",
			Vector3.new(1, 1, 1),
			Vector3.new(sx, 14.8, sz),
			C.Gold,
			{ Material = Enum.Material.Neon }
		)
	end
	giftBox(workshop, 46, -64, 3.4, C.Lilac, C.Gold, nil, 25)
	giftBox(workshop, 18, -62, 2.4, C.Teal, C.Snow, nil, -20)
end
task.wait()

---------------------------------------------------------------------------
-- 7. Gameplay regions: snowflakes, treasure, toss landings
---------------------------------------------------------------------------
-- Village: a wide band plus the spawn strip (kept inside the glass).
region(gameplay, Tags.SnowflakeSpawn, "Village", -56, 56, -11, 48)
region(gameplay, Tags.SnowflakeSpawn, "Village", -22, 22, 48, 70)
region(gameplay, Tags.TreasureSpawn, "Village", -56, 56, -11, 48)
region(gameplay, Tags.TreasureSpawn, "Village", -22, 22, 48, 70)
-- Forest and Workshop (north quarters).
region(gameplay, Tags.SnowflakeSpawn, "Forest", -56, -4, -56, -19)
region(gameplay, Tags.SnowflakeSpawn, "Forest", -30, -4, -72, -56)
region(gameplay, Tags.TreasureSpawn, "Forest", -56, -4, -56, -19)
region(gameplay, Tags.TreasureSpawn, "Forest", -30, -4, -72, -56)
region(gameplay, Tags.SnowflakeSpawn, "Workshop", 4, 56, -56, -19)
region(gameplay, Tags.SnowflakeSpawn, "Workshop", 4, 30, -72, -56)
region(gameplay, Tags.TreasureSpawn, "Workshop", 4, 56, -56, -19)
region(gameplay, Tags.TreasureSpawn, "Workshop", 4, 30, -72, -56)
-- Toss landings: open ground in the Village only (everyone has the Village unlocked).
for _, p in { { -20, 30 }, { 20, 22 }, { -42, 2 }, { 42, 4 }, { 0, -6 }, { -6, 64 } } do
	local pad =
		ghost(part(gameplay, "TossLanding", Vector3.new(10, 0.2, 10), CFrame.new(p[1], -0.1, p[2]), C.Mint))
	tag(pad, Tags.TossLanding, "Village")
end
task.wait()

---------------------------------------------------------------------------
-- 8. The giant kid outside the glass (cheerful: rosy cheeks, big smile, beanie, mittens)
---------------------------------------------------------------------------
do
	local kid = Instance.new("Model")
	kid.Name = "GiantKid"
	kid.Parent = Map
	local hc = Vector3.new(0, 120, -270) -- head centre
	local hr = 105
	local function onFace(dx, dy, inset)
		local dz = math.sqrt(math.max(0, hr * hr - dx * dx - dy * dy))
		return hc + Vector3.new(dx, dy, dz - (inset or 0))
	end
	local noShadow = { CastShadow = false, CanCollide = false, CanQuery = false }
	ball(kid, "Head", Vector3.new(hr * 2, hr * 2, hr * 2), hc, C.Skin, noShadow)
	-- Ears
	ball(kid, "Ear", Vector3.new(26, 36, 20), hc + Vector3.new(-hr + 4, -5, 0), C.Skin, noShadow)
	ball(kid, "Ear", Vector3.new(26, 36, 20), hc + Vector3.new(hr - 4, -5, 0), C.Skin, noShadow)
	-- Eyes: big happy ovals with shines
	for _, sx in { -36, 36 } do
		local e = ball(kid, "Eye", Vector3.new(20, 30, 14), onFace(sx, 18, 4), C.Ink, noShadow)
		e.CFrame = CFrame.lookAt(e.Position, e.Position + (e.Position - hc))
		ball(kid, "EyeShine", Vector3.new(7, 7, 4), onFace(sx + 4, 25, -1), Color3.new(1, 1, 1), noShadow)
		local bp = onFace(sx, 40, -1)
		part(
			kid,
			"Brow",
			Vector3.new(22, 4, 4),
			CFrame.lookAt(bp, bp + (bp - hc)) * CFrame.Angles(0, 0, math.rad(sx > 0 and -8 or 8)),
			Color3.fromRGB(120, 70, 40),
			noShadow
		)
	end
	-- Rosy cheeks
	for _, sx in { -60, 60 } do
		local c = ball(kid, "Cheek", Vector3.new(34, 22, 10), onFace(sx, -14, 3), C.Cheek, noShadow)
		c.CFrame = CFrame.lookAt(c.Position, c.Position + (c.Position - hc))
	end
	-- Nose
	ball(kid, "Nose", Vector3.new(22, 18, 20), onFace(0, 0, -4), Color3.fromRGB(255, 180, 150), noShadow)
	-- Big open smile: a dark half-moon with a pink tongue
	for i = -5, 5 do
		local t = i / 5
		local mx = t * 34
		local my = -32 - (1 - t * t) * 16
		ball(kid, "Smile", Vector3.new(11, 11, 6), onFace(mx, my, 2), Color3.fromRGB(120, 30, 50), noShadow)
	end
	for i = -4, 4 do
		local t = i / 4
		ball(
			kid,
			"SmileFill",
			Vector3.new(10, 14, 5),
			onFace(t * 26, -38 - (1 - t * t) * 6, 0.5),
			Color3.fromRGB(120, 30, 50),
			noShadow
		)
	end
	ball(kid, "Tongue", Vector3.new(24, 9, 5), onFace(0, -44, -0.8), Color3.fromRGB(255, 120, 140), noShadow)
	-- Beanie with pom-pom
	ball(kid, "Beanie", Vector3.new(200, 200, 200), hc + Vector3.new(0, 60, -6), C.Candy, noShadow)
	local brim = cyl(kid, "BeanieBrim", hr * 2 + 14, 22, hc.X, hc.Y + 48, hc.Z, C.Snow, noShadow)
	brim.Material = Enum.Material.Fabric
	ball(
		kid,
		"PomPom",
		Vector3.new(50, 50, 50),
		hc + Vector3.new(0, 165, -10),
		C.Snow,
		{ CastShadow = false, CanCollide = false, CanQuery = false, Material = Enum.Material.Fabric }
	)
	-- Body (sweater) behind the table edge
	ball(kid, "Sweater", Vector3.new(300, 220, 200), Vector3.new(0, -60, -330), C.Pine, noShadow)
	-- Arms reaching to mittens that cup the globe
	for _, sx in { -1, 1 } do
		local shoulder = Vector3.new(sx * 120, -10, -300)
		local hand = Vector3.new(sx * 96, -8, -84) -- just outside the glass
		local len = (hand - shoulder).Magnitude
		local arm = part(
			kid,
			"Arm",
			Vector3.new(len, 50, 50),
			CFrame.lookAt((shoulder + hand) / 2, hand) * CFrame.Angles(0, math.rad(90), 0),
			C.Pine,
			noShadow
		)
		arm.Shape = Enum.PartType.Cylinder
		ball(kid, "Mitten", Vector3.new(60, 52, 70), hand, C.Candy, noShadow)
		ball(kid, "Thumb", Vector3.new(24, 30, 24), hand + Vector3.new(-sx * 26, 14, 18), C.Candy, noShadow)
		local cuff = ball(kid, "Cuff", Vector3.new(30, 58, 58), shoulder:Lerp(hand, 0.82), C.Snow, noShadow)
		cuff.CFrame = CFrame.lookAt(cuff.Position, hand) * CFrame.Angles(0, math.rad(90), 0)
		cuff.Material = Enum.Material.Fabric
	end
end
task.wait()

---------------------------------------------------------------------------
-- 9. Lighting: bright, cosy daytime
---------------------------------------------------------------------------
Lighting.ClockTime = 14.5
Lighting.Brightness = 2.6
Lighting.Ambient = Color3.fromRGB(150, 160, 190)
Lighting.OutdoorAmbient = Color3.fromRGB(170, 180, 210)
Lighting.EnvironmentDiffuseScale = 0.6
Lighting.EnvironmentSpecularScale = 0.4
Lighting.GlobalShadows = true
Lighting.ShadowSoftness = 0.4
local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
if atmo then
	atmo.Density = 0.18
	atmo.Haze = 0
	atmo.Glare = 0
	atmo.Color = Color3.fromRGB(220, 235, 255)
	atmo.Decay = Color3.fromRGB(150, 190, 255)
end
local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
if bloom then
	bloom.Intensity = 0.6
	bloom.Size = 30
	bloom.Threshold = 1.6
end
local dof = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
if dof then
	dof.Enabled = false
end
local cc = Lighting:FindFirstChild("SnowGlobeColor") or Instance.new("ColorCorrectionEffect")
cc.Name = "SnowGlobeColor"
cc.Saturation = 0.15
cc.Contrast = 0.05
cc.Brightness = 0.02
cc.Parent = Lighting

Players.CharacterAutoLoads = true
workspace.Gravity = 196.2

local counts = {}
for name in Tags do
	counts[name] = #CollectionService:GetTagged(name)
end
return counts
