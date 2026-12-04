--!strict
-- Every tunable number lives here. Gameplay code must read from this module,
-- never hard-code values, so balance passes touch one file.

local Config = {}

-- Cycle (seconds). Total 75.
Config.Cycle = table.freeze({
	Collect = 50,
	Warning = 5,
	Shake = 6,
	TreasureRain = 14,
	MegaEvery = 5, -- every 5th shake is a Mega Shake
})

-- Hold spots
Config.HoldSpots = table.freeze({
	SeatsPerSpot = 2,
	ActiveRatio = 0.4, -- active spots = ceil(players * ratio), at least MinActive
	MinActive = 1,
	MaxHoldDistance = 10, -- studs; server rejects holds farther than this
	SeatSideGap = 1.5, -- studs between the spot's side and a holding player
})

-- Toss
Config.Toss = table.freeze({
	SatchelLossFraction = 0.5, -- drop half the satchel; never coins, ornaments or shelf
	TweenTime = 1.2,
	DizzyTime = 2,
	TossDelay = 1.5, -- seconds into Shake when anyone not holding gets tossed (late grabs still count before this)
	ArcHeight = 35, -- studs; peak of the toss flight
	SpillPieces = 8, -- the lost snowflakes spill as at most this many pickups
	SpillRadius = 7, -- studs around the toss point
	SpillDespawn = 25, -- seconds before unclaimed spill pickups melt
})

-- Client effects (fx thread). Looks only; nothing here changes gameplay.
Config.Fx = table.freeze({
	-- Camera shake (multipliers of a base wobble). Warning ramps up to WarningAmp over the 5 s.
	WarningAmp = 0.18,
	ShakeAmp = 1,
	MegaAmp = 1.6,
	ShakeMoveStuds = 0.5, -- camera position jitter at amp 1
	ShakeTurnDegrees = 1.4, -- camera rotation jitter at amp 1
	ShakeFrequency = 7, -- noise speed
	TiltDegrees = 9, -- slow side-to-side roll of the whole globe
	MegaTiltDegrees = 15,
	TiltSpeed = 1.7, -- roll cycles: radians per second
	RampSeconds = 0.35, -- ease in/out of the shake
	ReducedMotionScale = 0.35, -- players with Reduced Motion on get a gentler shake
	-- Particles
	MobileParticleScale = 0.6, -- touch-only devices emit fewer particles
	SnowBlastRate = 120,
	MegaSnowBlastRate = 200,
	PickupPopThrottle = 0.07, -- min seconds between snowflake pops
	-- Rare moments
	CosmicSkySeconds = 8,
	SlowMoSeconds = 1.2,
	SlowMoFov = 52,
	GlobeCeptionNameSeconds = 14,
	GlassNameHeight = 55, -- studs above the globe floor where Globe-ception names appear
	TreasureBeamHeight = 70,
	-- Golden Globe over the head
	GlobeHeight = 3.2, -- studs above the head
	GlobeSize = 1.7,
	GlobeBobStuds = 0.25,
	GlobeSpinSeconds = 7,
	GlobeRingRadius = 1.7,
	GlobeCullDistance = 250, -- hide other players' globes farther than this
})

-- Survive streak: x1.1 per shake survived, capped at x2
Config.Streak = table.freeze({
	StepMultiplier = 0.1,
	MaxMultiplier = 2,
})

-- Snowflakes
Config.Snowflakes = table.freeze({
	MaxOnMap = 120,
	RespawnInterval = 0.5,
	CoinsPerSnowflake = 1, -- times streak multiplier
	PickupRadius = 4,
	PickupCheckInterval = 0.1, -- server pickup scan rate
	HoverHeight = 2.5, -- studs above the spawn surface
	FallbackRadius = 60, -- if no SnowflakeSpawn parts are tagged, spawn in this radius around the origin (greybox testing)
	FullNotifyCooldown = 5, -- seconds between "Satchel full!" toasts
})

-- Treasure
Config.Treasure = table.freeze({
	SharedPerShake = 3,
	SharedPerMegaShake = 6,
	PityLimit = 40, -- Diamond Ice or better guaranteed within this many Gifts
	ClaimDistance = 8, -- server-side check for first touch
	DespawnAfter = 30,
})

-- Upgrades: Levels[n] is the value at level n; Prices[n] is the cost to reach level n (1 is free).
Config.Upgrades = table.freeze({
	Satchel = table.freeze({ Levels = { 50, 100, 250, 600, 1500 }, Prices = { 0, 150, 600, 2000, 7500 } }),
	Boots = table.freeze({ Levels = { 16, 18, 20, 22, 24 }, Prices = { 0, 200, 800, 2500, 8000 } }),
	Magnet = table.freeze({ Levels = { 0, 6, 10, 14 }, Prices = { 0, 400, 1800, 6000 } }),
})

-- Areas, in unlock order. Odds multipliers are applied by Rarity.Roll.
Config.Areas = table.freeze({
	table.freeze({ Id = "Village", Name = "Snowy Village", Price = 0, AuroraCosmicMultiplier = 1 }),
	table.freeze({ Id = "Forest", Name = "Candy Cane Forest", Price = 2500, AuroraCosmicMultiplier = 1.5 }),
	table.freeze({ Id = "Workshop", Name = "Santa's Workshop", Price = 15000, AuroraCosmicMultiplier = 2 }),
})

Config.MegaShakeHighTierMultiplier = 2 -- Diamond Ice and up

-- Toy Shop (chase thread)
Config.Shop = table.freeze({
	SellDistance = 14, -- studs from a ToyShop part's surface; Auto-Sell pass skips this
})

-- Gifts (chase thread)
Config.Gifts = table.freeze({
	DropHeight = 6, -- studs above the player's feet the Gift appears at
	FeetOffset = 4, -- studs in front of the player so it lands where they can see it
})

-- In-world leaderboards (chase thread)
Config.Leaderboards = table.freeze({
	TopCount = 10,
	RefreshInterval = 60, -- seconds between board refreshes and score uploads
	RarestFindStore = "RarestFind_v1",
	BestStreakStore = "BestStreak_v1",
})

-- Monetization. Fill in real ids after creating them in Creator Hub. 0 = not created yet.
Config.GamePasses = table.freeze({
	BigSatchel = 0, -- 2x carry cap
	AutoSell = 0, -- sell from anywhere
	FrostTrailVIP = 0, -- cosmetic trail + chat tag
})
Config.DevProducts = table.freeze({
	SnowDay = 0, -- server 2x snowflakes 15 min
	SnowAngel3 = 0, -- 3 charges: keep satchel when tossed (shop only, never on toss screen)
	GiantsHug = 0, -- cosmetic server moment
})
Config.SnowDayDuration = 15 * 60
Config.SnowDayMultiplier = 2 -- snowflake coins while Snow Day is on (server-wide)
Config.BigSatchelMultiplier = 2 -- carry cap multiplier for the Big Satchel pass
Config.SnowAngelsPerPurchase = 3
Config.PurchaseHistoryLimit = 50 -- receipt ids kept for ProcessReceipt idempotency

-- Advent Calendar (money thread): one free Gift a day, UTC days, 1 December to LastDay December.
Config.Advent = table.freeze({
	Month = 12,
	LastDay = 25,
})

-- CollectionService tags the map uses. The map thread tags parts; services look them up.
Config.Tags = table.freeze({
	HoldSpot = "HoldSpot", -- BasePart; attribute AreaId
	SnowflakeSpawn = "SnowflakeSpawn", -- BasePart region; attribute AreaId
	TreasureSpawn = "TreasureSpawn", -- BasePart region; attribute AreaId
	TossLanding = "TossLanding", -- BasePart; safe landing points
	ToyShop = "ToyShop", -- sell zone
	AreaGate = "AreaGate", -- attribute AreaId
	PlayerSpawn = "PlayerSpawn",
	Leaderboard = "Leaderboard", -- BasePart; attribute Board = "RarestFind" | "BestStreak"; board drawn on its Front face
})

-- Visual style (Morris's taste: bright toy cartoon, chunky glossy UI, Fredoka One)
Config.Style = table.freeze({
	Font = Enum.Font.FredokaOne,
	Colors = table.freeze({
		Snow = Color3.fromRGB(245, 250, 255),
		Sky = Color3.fromRGB(70, 160, 255),
		Candy = Color3.fromRGB(255, 77, 109),
		Gold = Color3.fromRGB(255, 196, 41),
		Pine = Color3.fromRGB(46, 184, 114),
		Ink = Color3.fromRGB(28, 32, 58), -- outlines and text strokes
	}),
	TweenFast = 0.12,
	TweenNormal = 0.25,
})

return table.freeze(Config)
