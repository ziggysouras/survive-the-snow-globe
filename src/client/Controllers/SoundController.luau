--!strict
-- OWNER: fx thread.
-- All sounds: pickups (pitch 0.9-1.1), shake rumble, giggle, banners, music with mute.
--
-- Use from any controller:
--   SoundController.Play("Pickup")                       -- 2D (UI-style) sound
--   SoundController.Play("Toss", { pitch = 1.1 })        -- options: pitch, volume, at (Vector3 or BasePart for 3D)
--   SoundController.SetLoop("Rumble", true, 0.5)         -- start/stop a looping sound, fade to volume
--   SoundController.SetMusicMuted(true)                  -- the HUD mute button calls this
--
-- Ids marked PLACEHOLDER are Roblox built-in sounds so the game is never silent.
-- Swap them for Creator Store sounds (cartoon boing, bright chime, rising sparkle, giggle, rumble, music).
-- An empty id plays nothing.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

type SoundDef = { id: string, volume: number, pitchJitter: number? }

local SOUNDS: { [string]: SoundDef } = {
	Pickup = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.25, pitchJitter = 0.1 }, -- PLACEHOLDER
	Survive = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.5 }, -- PLACEHOLDER bright chime
	Toss = { id = "rbxasset://sounds/swoosh.wav", volume = 0.6, pitchJitter = 0.05 }, -- PLACEHOLDER cartoon boing
	Land = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 0.7 }, -- PLACEHOLDER
	Angel = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.5 }, -- PLACEHOLDER harp
	Puff = { id = "rbxasset://sounds/swoosh.wav", volume = 0.3, pitchJitter = 0.1 }, -- PLACEHOLDER soft poof
	Rare = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.6 }, -- PLACEHOLDER rising sparkle
	Banner = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.45 }, -- PLACEHOLDER
	Fanfare = { id = "", volume = 0.8 }, -- Golden Globe earned / Cosmic / Secret
	Whoosh = { id = "rbxasset://sounds/swoosh.wav", volume = 0.5 }, -- PLACEHOLDER snow blast gust
	Rumble = { id = "", volume = 0.6 }, -- looping low rumble (Warning + Shake)
	Giggle = { id = "", volume = 0.8 }, -- giant kid giggle at the start of the shake
	Music = { id = "", volume = 0.3 }, -- looping cozy background music
	-- UI sounds (the UI thread calls UI/Sound.Play(name, extra); we play them here)
	Click = { id = "rbxasset://sounds/button.wav", volume = 0.4, pitchJitter = 0.05 }, -- PLACEHOLDER
	Hover = { id = "", volume = 0.15 },
	Error = { id = "rbxasset://sounds/button.wav", volume = 0.4 }, -- PLACEHOLDER soft bonk (played low)
	Open = { id = "rbxasset://sounds/swoosh.wav", volume = 0.25 }, -- PLACEHOLDER
	Close = { id = "rbxasset://sounds/swoosh.wav", volume = 0.2 }, -- PLACEHOLDER
	Buy = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.5 }, -- PLACEHOLDER soft cha-ching
	Sell = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.45 }, -- PLACEHOLDER
	Coins = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.15, pitchJitter = 0.05 }, -- PLACEHOLDER coin blip
	Tick = { id = "rbxasset://sounds/button.wav", volume = 0.5 }, -- PLACEHOLDER countdown tick
	Shout = { id = "rbxasset://sounds/swoosh.wav", volume = 0.5 }, -- PLACEHOLDER
	Hold = { id = "rbxasset://sounds/action_jump_land.mp3", volume = 0.5 }, -- PLACEHOLDER grab
	Toast = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.2 }, -- PLACEHOLDER
	GiftReady = { id = "rbxasset://sounds/electronicpingshort.wav", volume = 0.35 }, -- PLACEHOLDER
}

-- Tier rank (1-7) by tier id, for pitching rare sounds higher.
local TIER_RANK: { [string]: number } =
	{ Frosty = 1, Sparkly = 2, Glacier = 3, DiamondIce = 4, Aurora = 5, Cosmic = 6, Secret = 7 }

local SoundController = {}

local sfxGroup: SoundGroup
local musicGroup: SoundGroup
local loops: { [string]: Sound } = {}
local random = Random.new()

local function makeGroup(name: string, volume: number): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name = name
	g.Volume = volume
	g.Parent = SoundService
	return g
end

local function newSound(def: SoundDef, group: SoundGroup): Sound
	local s = Instance.new("Sound")
	s.SoundId = def.id
	s.Volume = def.volume
	s.SoundGroup = group
	return s
end

export type PlayOptions = { pitch: number?, volume: number?, at: (Vector3 | BasePart)? }

-- Plays a one-shot sound. Returns nil if the sound has no id yet.
function SoundController.Play(name: string, options: PlayOptions?): Sound?
	local def = SOUNDS[name]
	if not def or def.id == "" then
		return nil
	end
	local opts = options or {}
	local s = newSound(def, sfxGroup)
	local jitter = def.pitchJitter or 0
	s.PlaybackSpeed = (opts.pitch or 1) * (1 + random:NextNumber(-jitter, jitter))
	if opts.volume then
		s.Volume = def.volume * opts.volume
	end
	local at = opts.at
	if typeof(at) == "Vector3" then
		local att = Instance.new("Attachment")
		att.WorldPosition = at
		att.Parent = workspace.Terrain
		s.RollOffMaxDistance = 180
		s.Parent = att
		s.Ended:Once(function()
			att:Destroy()
		end)
	elseif typeof(at) == "Instance" then
		s.RollOffMaxDistance = 180
		s.Parent = at
		s.Ended:Once(function()
			s:Destroy()
		end)
	else
		s.Parent = SoundService
		s.Ended:Once(function()
			s:Destroy()
		end)
	end
	s:Play()
	return s
end

-- Starts or stops a looping sound with a short fade.
function SoundController.SetLoop(name: string, on: boolean, volume: number?, fadeSeconds: number?)
	local def = SOUNDS[name]
	if not def or def.id == "" then
		return
	end
	local fade = TweenInfo.new(fadeSeconds or 0.5, Enum.EasingStyle.Sine)
	local s = loops[name]
	if on then
		if not s then
			s = newSound(def, if name == "Music" then musicGroup else sfxGroup)
			s.Looped = true
			s.Volume = 0
			s.Parent = SoundService
			loops[name] = s
		end
		if not s.IsPlaying then
			s:Play()
		end
		TweenService:Create(s, fade, { Volume = def.volume * (volume or 1) }):Play()
	elseif s then
		local t = TweenService:Create(s, fade, { Volume = 0 })
		t.Completed:Once(function()
			if s.Volume <= 0.001 then
				s:Stop()
			end
		end)
		t:Play()
	end
end

function SoundController.SetMusicMuted(muted: boolean)
	TweenService:Create(musicGroup, TweenInfo.new(0.3), { Volume = if muted then 0 else 1 }):Play()
end

function SoundController.IsMusicMuted(): boolean
	return musicGroup.Volume < 0.5
end

function SoundController.Init()
	sfxGroup = makeGroup("SnowGlobeSfx", 1)
	musicGroup = makeGroup("SnowGlobeMusic", 1)
end

-- Plays a sound the UI asked for through UI/Sound.
local function onUISound(name: string, extra: any)
	if name == "Tick" then
		SoundController.Play("Tick", { pitch = 1 + ((tonumber(extra) or 1) - 1) * 0.15 })
	elseif name == "Error" then
		SoundController.Play("Error", { pitch = 0.6 })
	elseif name == "Reveal" or name == "Banner" then
		local r = TIER_RANK[tostring(extra)] or 1
		if name == "Reveal" then
			SoundController.Play(if r >= 3 then "Rare" else "Puff", { pitch = 0.9 + r * 0.08 })
		else
			SoundController.Play("Banner", { pitch = 0.9 + r * 0.06 })
		end
		if r >= 6 then
			SoundController.Play("Fanfare")
		end
	else
		SoundController.Play(name)
	end
end

function SoundController.Start()
	SoundController.SetLoop("Music", true, 1, 2)
	-- UI/Sound is the UI thread's hook module; skip quietly if it isn't there yet.
	local ui = script.Parent.Parent:FindFirstChild("UI")
	local hook = ui and ui:FindFirstChild("Sound")
	if hook and hook:IsA("ModuleScript") then
		local ok, UISound = pcall(require, hook)
		if ok and type(UISound) == "table" and type(UISound.Connect) == "function" then
			UISound.Connect(onUISound)
		end
	end
end

return SoundController
