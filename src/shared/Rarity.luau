--!strict
-- The single rarity table. Used by Gifts, shared treasures, and the tests, so the numbers never drift.
-- Pure Luau: no Roblox APIs, so Lune tests can require it. Callers pass an rng function returning [0, 1).
-- All of this is FREE luck. Robux must never change these odds.

export type TierId = "Frosty" | "Sparkly" | "Glacier" | "DiamondIce" | "Aurora" | "Cosmic" | "Secret"

export type Tier = {
	Id: TierId,
	Rank: number, -- 1 = most common
	Name: string,
	Chance: number, -- base chance per roll
	Color: { number }, -- RGB 0-255 (no Color3 so Lune can load this)
	Effect: string, -- what the client shows when it is found
	Banner: boolean, -- announce to the whole server
}

export type RollOptions = {
	areaMultiplier: number?, -- Aurora and Cosmic chance multiplier for the area (1, 1.5, 2)
	isMega: boolean?, -- Mega Shake: x2 Diamond Ice and up
	isSharedDrop: boolean?, -- Secret can only drop from Mega Shake shared drops
	pity: number?, -- Gifts since last Diamond Ice+; at PityLimit - 1 the roll is forced to Diamond Ice+
}

local Rarity = {}

Rarity.PityLimit = 40
Rarity.MegaHighTierMultiplier = 2

Rarity.Tiers = table.freeze({
	table.freeze({
		Id = "Frosty",
		Rank = 1,
		Name = "Frosty",
		Chance = 0.62,
		Color = { 220, 240, 255 },
		Effect = "SnowPuff",
		Banner = false,
	}),
	table.freeze({
		Id = "Sparkly",
		Rank = 2,
		Name = "Sparkly",
		Chance = 0.25,
		Color = { 120, 230, 255 },
		Effect = "Sparkles",
		Banner = false,
	}),
	table.freeze({
		Id = "Glacier",
		Rank = 3,
		Name = "Glacier",
		Chance = 0.09,
		Color = { 60, 140, 255 },
		Effect = "Beam",
		Banner = false,
	}),
	table.freeze({
		Id = "DiamondIce",
		Rank = 4,
		Name = "Diamond Ice",
		Chance = 0.034,
		Color = { 190, 120, 255 },
		Effect = "BeamBanner",
		Banner = true,
	}),
	table.freeze({
		Id = "Aurora",
		Rank = 5,
		Name = "Aurora",
		Chance = 0.0055,
		Color = { 80, 255, 170 },
		Effect = "BannerArrow",
		Banner = true,
	}),
	table.freeze({
		Id = "Cosmic",
		Rank = 6,
		Name = "Cosmic Blizzard",
		Chance = 1 / 2000,
		Color = { 255, 90, 200 },
		Effect = "AuroraSky",
		Banner = true,
	}),
	table.freeze({
		Id = "Secret",
		Rank = 7,
		Name = "Globe-ception",
		Chance = 1 / 50000,
		Color = { 255, 215, 60 },
		Effect = "NameOnGlass",
		Banner = true,
	}),
} :: { Tier })

Rarity.ById = {} :: { [TierId]: Tier }
for _, tier in Rarity.Tiers do
	Rarity.ById[tier.Id] = tier
end
table.freeze(Rarity.ById)

-- Returns the adjusted chance table for these options (Frosty absorbs the remainder).
function Rarity.Weights(options: RollOptions?): { [TierId]: number }
	local opts = options or {}
	local areaMult = opts.areaMultiplier or 1
	local megaMult = if opts.isMega then Rarity.MegaHighTierMultiplier else 1
	local forceHigh = (opts.pity or 0) >= Rarity.PityLimit - 1

	local weights: { [TierId]: number } = {}
	local nonFrosty = 0
	for _, tier in Rarity.Tiers do
		if tier.Id == "Frosty" then
			continue
		end
		local w = tier.Chance
		if tier.Id == "Secret" and not (opts.isMega and opts.isSharedDrop) then
			w = 0
		end
		if tier.Rank >= 4 then
			w *= megaMult
		end
		if tier.Id == "Aurora" or tier.Id == "Cosmic" then
			w *= areaMult
		end
		if forceHigh and tier.Rank < 4 then
			w = 0
		end
		weights[tier.Id] = w
		nonFrosty += w
	end

	if forceHigh then
		-- Pity: renormalise so only Diamond Ice and up can drop.
		weights.Frosty = 0
		for id, w in weights do
			weights[id] = w / nonFrosty
		end
	else
		weights.Frosty = math.max(0, 1 - nonFrosty)
	end
	return weights
end

-- Rolls one tier. rng must return a number in [0, 1).
function Rarity.Roll(rng: () -> number, options: RollOptions?): Tier
	local weights = Rarity.Weights(options)
	local r = rng()
	local acc = 0
	-- Walk rarest first so float rounding can only ever favour the common tier.
	for i = #Rarity.Tiers, 1, -1 do
		local tier = Rarity.Tiers[i]
		acc += weights[tier.Id]
		if r < acc then
			return tier
		end
	end
	return Rarity.Tiers[1]
end

-- New pity value after a Gift of this tier.
function Rarity.NextPity(pity: number, tier: Tier): number
	return if tier.Rank >= 4 then 0 else pity + 1
end

-- Coins given for a duplicate ornament.
Rarity.DuplicateCoins = table.freeze({
	Frosty = 10,
	Sparkly = 25,
	Glacier = 80,
	DiamondIce = 300,
	Aurora = 1500,
	Cosmic = 10000,
	Secret = 50000,
} :: { [TierId]: number })

return table.freeze(Rarity)
