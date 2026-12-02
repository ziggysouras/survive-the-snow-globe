--!strict
-- The 25 ornaments. Pure data (no Roblox APIs) so tests can load it.
-- Each area: 2 Frosty, 2 Sparkly, 1 Glacier, 1 Diamond Ice, 1 Aurora (21 "main") + 1 Cosmic each + 1 Secret.
-- Golden Globe = own all 21 main ornaments. Names past the Village set are placeholders until art is decided.

export type Ornament = {
	Id: string,
	Name: string,
	Tier: string, -- Rarity tier id
	AreaId: string?, -- nil only for the Secret (drops from any area during Mega Shakes)
	Main: boolean, -- counts toward the Golden Globe
}

local list: { Ornament } = {
	-- Snowy Village
	{ Id = "SnowflakeCharm", Name = "Snowflake Charm", Tier = "Frosty", AreaId = "Village", Main = true },
	{ Id = "CocoaMug", Name = "Cocoa Mug", Tier = "Frosty", AreaId = "Village", Main = true },
	{ Id = "Mitten", Name = "Mitten", Tier = "Sparkly", AreaId = "Village", Main = true },
	{ Id = "CandyCane", Name = "Candy Cane", Tier = "Sparkly", AreaId = "Village", Main = true },
	{ Id = "ToySoldier", Name = "Toy Soldier", Tier = "Glacier", AreaId = "Village", Main = true },
	{ Id = "MusicBox", Name = "Music Box", Tier = "DiamondIce", AreaId = "Village", Main = true },
	{ Id = "ReindeerBell", Name = "Glowing Reindeer Bell", Tier = "Aurora", AreaId = "Village", Main = true },
	{ Id = "IceDragon", Name = "Ice Dragon", Tier = "Cosmic", AreaId = "Village", Main = false },
	-- Candy Cane Forest
	{ Id = "Gumdrop", Name = "Gumdrop", Tier = "Frosty", AreaId = "Forest", Main = true },
	{ Id = "PeppermintSwirl", Name = "Peppermint Swirl", Tier = "Frosty", AreaId = "Forest", Main = true },
	{ Id = "GingerbreadKid", Name = "Gingerbread Kid", Tier = "Sparkly", AreaId = "Forest", Main = true },
	{ Id = "LollipopTree", Name = "Lollipop Tree", Tier = "Sparkly", AreaId = "Forest", Main = true },
	{ Id = "CandyOwl", Name = "Candy Owl", Tier = "Glacier", AreaId = "Forest", Main = true },
	{ Id = "SugarFox", Name = "Sugar Fox", Tier = "DiamondIce", AreaId = "Forest", Main = true },
	{ Id = "RainbowTaffy", Name = "Rainbow Taffy Crown", Tier = "Aurora", AreaId = "Forest", Main = true },
	{ Id = "CandyComet", Name = "Candy Comet", Tier = "Cosmic", AreaId = "Forest", Main = false },
	-- Santa's Workshop
	{ Id = "WoodenTrain", Name = "Wooden Train", Tier = "Frosty", AreaId = "Workshop", Main = true },
	{ Id = "Teddy", Name = "Teddy Bear", Tier = "Frosty", AreaId = "Workshop", Main = true },
	{ Id = "Jackbox", Name = "Jack-in-the-Box", Tier = "Sparkly", AreaId = "Workshop", Main = true },
	{ Id = "Nutcracker", Name = "Nutcracker", Tier = "Sparkly", AreaId = "Workshop", Main = true },
	{ Id = "ElfHat", Name = "Golden Elf Hat", Tier = "Glacier", AreaId = "Workshop", Main = true },
	{ Id = "SantasSack", Name = "Santa's Sack", Tier = "DiamondIce", AreaId = "Workshop", Main = true },
	{ Id = "NorthStar", Name = "North Star", Tier = "Aurora", AreaId = "Workshop", Main = true },
	{ Id = "SleighOfLights", Name = "Sleigh of Lights", Tier = "Cosmic", AreaId = "Workshop", Main = false },
	-- Secret
	{ Id = "GlobeCeption", Name = "Globe-ception", Tier = "Secret", AreaId = nil, Main = false },
}

local Ornaments = {}
Ornaments.List = list
Ornaments.ById = {} :: { [string]: Ornament }
Ornaments.MainCount = 0
for _, o in list do
	Ornaments.ById[o.Id] = o
	if o.Main then
		Ornaments.MainCount += 1
	end
end

-- Ornaments of a tier that can drop in an area (Secret ignores area).
function Ornaments.Pool(areaId: string, tier: string): { Ornament }
	local pool = {}
	for _, o in list do
		if o.Tier == tier and (o.AreaId == areaId or o.AreaId == nil) then
			table.insert(pool, o)
		end
	end
	return pool
end

-- True when a shelf ({ [ornamentId]: count }) has every main ornament.
function Ornaments.HasGoldenGlobe(shelf: { [string]: number }): boolean
	for _, o in list do
		if o.Main and (shelf[o.Id] or 0) < 1 then
			return false
		end
	end
	return true
end

return table.freeze(Ornaments)
