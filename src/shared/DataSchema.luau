--!strict
-- Saved player data (ProfileStore). DataService is the only code that writes it.
-- Bump Version and add a migration in DataService when the shape changes.

export type Data = {
	Version: number,
	Coins: number,
	Upgrades: { Satchel: number, Boots: number, Magnet: number }, -- levels, 1-based
	Areas: { [string]: boolean }, -- unlocked area ids
	Shelf: { [string]: number }, -- ornamentId -> count owned
	Pity: number, -- Gifts since last Diamond Ice+
	BestStreak: number,
	RarestFindRank: number, -- best Rarity rank ever found (leaderboard)
	SnowAngels: number, -- charges from the dev product
	GoldenGlobe: boolean,
	Advent: { LastClaimDay: number, Claimed: { [string]: boolean } }, -- day = "2026-12-14"
	Stats: { Shakes: number, Survived: number, Tossed: number, SnowflakesCollected: number },
	PurchaseHistory: { string }, -- processed receipt ids (last 50) for ProcessReceipt safety
}

local DataSchema = {}

DataSchema.StoreName = "PlayerData_v1"
DataSchema.Version = 1

DataSchema.Template = {
	Version = 1,
	Coins = 0,
	Upgrades = { Satchel = 1, Boots = 1, Magnet = 1 },
	Areas = { Village = true },
	Shelf = {},
	Pity = 0,
	BestStreak = 0,
	RarestFindRank = 0,
	SnowAngels = 0,
	GoldenGlobe = false,
	Advent = { LastClaimDay = 0, Claimed = {} },
	Stats = { Shakes = 0, Survived = 0, Tossed = 0, SnowflakesCollected = 0 },
	PurchaseHistory = {},
} :: Data

-- Session-only state (not saved), kept by the services that own it.
-- Satchel snowflakes, current streak and holding spot live here so a crash never loses saved progress.
export type Session = {
	Satchel: number,
	Streak: number,
	HoldingSpot: Instance?,
}

return table.freeze(DataSchema)
