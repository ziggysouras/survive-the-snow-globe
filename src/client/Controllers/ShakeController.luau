--!strict
-- OWNER: fx thread.
-- Camera wobble and tilt during Shake (bigger in Mega), sideways snow blast, rumble and giggle.
-- Reacts to CycleChanged only; the server owns the clock. Works for late joiners (uses endsAt).
--
-- Other controllers may call:
--   ShakeController.Jolt(strength)   -- one quick camera bump (toss, landing, big finds)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local CycleState = require(ReplicatedStorage.Shared.CycleState)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SoundController = require(script.Parent.SoundController)

local FX = Config.Fx

local ShakeController = {}

local amp = 0 -- current shake strength (eased)
local targetAmp = 0
local tiltDegrees = FX.TiltDegrees
local jolt = 0
local phaseToken = 0 -- bumps on every phase change so old timers stop
local motionScale = 1
local seed = math.random() * 1000

-- Snow blast: one invisible part in front of the camera with a box emitter.
local blastPart: Part
local blastEmitter: ParticleEmitter
local blastRate = 0

local function particleScale(): number
	return if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		then FX.MobileParticleScale
		else 1
end

local function readReducedMotion(): boolean
	local ok, value = pcall(function()
		return (UserSettings():GetService("UserGameSettings") :: any).ReducedMotion
	end)
	return ok and value == true
end

local function buildBlast()
	blastPart = Instance.new("Part")
	blastPart.Name = "SnowBlast"
	blastPart.Anchored = true
	blastPart.CanCollide = false
	blastPart.CanQuery = false
	blastPart.CanTouch = false
	blastPart.CastShadow = false
	blastPart.Transparency = 1
	blastPart.Size = Vector3.new(46, 30, 14)

	blastEmitter = Instance.new("ParticleEmitter")
	blastEmitter.Texture = "rbxasset://textures/particles/smoke_main.dds"
	blastEmitter.Shape = Enum.ParticleEmitterShape.Box
	blastEmitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	blastEmitter.Rate = 0
	blastEmitter.Lifetime = NumberRange.new(0.5, 0.9)
	blastEmitter.Speed = NumberRange.new(0)
	blastEmitter.Drag = 1
	blastEmitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.18),
		NumberSequenceKeypoint.new(1, 0.08),
	})
	blastEmitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.1),
		NumberSequenceKeypoint.new(0.8, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	blastEmitter.Color = ColorSequence.new(Config.Style.Colors.Snow)
	blastEmitter.LightEmission = 0.4
	blastEmitter.Rotation = NumberRange.new(0, 360)
	blastEmitter.RotSpeed = NumberRange.new(-200, 200)
	blastEmitter.Parent = blastPart
	blastPart.Parent = workspace.CurrentCamera
end

local function setBlast(rate: number)
	blastRate = rate * particleScale()
	blastEmitter.Rate = blastRate
end

local function onRender(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local k = math.min(1, dt / math.max(FX.RampSeconds, 0.01))
	amp += (targetAmp - amp) * k
	jolt = math.max(0, jolt - dt * 4)

	if blastRate > 0 then
		blastPart.CFrame = camera.CFrame * CFrame.new(0, 0, -12)
	end

	local strength = (amp + jolt) * motionScale
	if strength < 0.002 then
		return
	end

	local t = os.clock()
	local f = FX.ShakeFrequency
	local nx = math.noise(t * f, seed, 0)
	local ny = math.noise(seed, t * f, 1)
	local nr = math.noise(t * f * 0.8, 2, seed)
	local move = FX.ShakeMoveStuds * strength
	local turn = math.rad(FX.ShakeTurnDegrees) * strength
	-- Slow roll of the whole globe (only from the real shake, not jolts).
	local roll = math.sin(t * FX.TiltSpeed) * math.rad(tiltDegrees) * amp * motionScale

	camera.CFrame = camera.CFrame
		* CFrame.new(nx * move, ny * move, 0)
		* CFrame.Angles(ny * turn, nx * turn, roll + nr * turn)

	-- Snow blows "downhill" with the tilt.
	if blastRate > 0 then
		local side = if math.cos(t * FX.TiltSpeed) >= 0 then 1 else -1
		blastEmitter.Acceleration = camera.CFrame.RightVector * (side * 160) + Vector3.new(0, -25, 0)
	end
end

local function onCycle(state: string, endsAt: number, _shakeIndex: number, isMega: boolean)
	phaseToken += 1
	local token = phaseToken
	local remaining = math.max(0, endsAt - workspace:GetServerTimeNow())
	motionScale = if readReducedMotion() then FX.ReducedMotionScale else 1

	if state == CycleState.Warning then
		-- Rumble builds up over the warning.
		tiltDegrees = 0
		setBlast(0)
		SoundController.SetLoop("Rumble", true, 0.35, 0.5)
		local total = math.max(remaining, 0.1)
		task.spawn(function()
			while token == phaseToken do
				local left = math.max(0, endsAt - workspace:GetServerTimeNow())
				targetAmp = FX.WarningAmp * (1 - left / total) * (if isMega then 1.5 else 1)
				if left <= 0 then
					break
				end
				task.wait(0.1)
			end
		end)
	elseif state == CycleState.Shake then
		targetAmp = if isMega then FX.MegaAmp else FX.ShakeAmp
		tiltDegrees = if isMega then FX.MegaTiltDegrees else FX.TiltDegrees
		jolt = 0.8
		setBlast(if isMega then FX.MegaSnowBlastRate else FX.SnowBlastRate)
		SoundController.SetLoop("Rumble", true, if isMega then 1.2 else 1, 0.2)
		SoundController.Play("Giggle", { pitch = if isMega then 0.85 else 1 })
		SoundController.Play("Whoosh")
		-- Ease out a little before the server ends the phase.
		task.delay(math.max(0, remaining - FX.RampSeconds), function()
			if token == phaseToken then
				targetAmp = 0
				setBlast(0)
				SoundController.SetLoop("Rumble", false, 0, 0.6)
			end
		end)
	else
		targetAmp = 0
		setBlast(0)
		SoundController.SetLoop("Rumble", false, 0, 0.6)
	end
end

-- One quick camera bump that fades in about a quarter second.
function ShakeController.Jolt(strength: number?)
	jolt = math.max(jolt, strength or 0.6)
end

-- Plays a shake locally without the server (Studio preview keys in FxController).
function ShakeController.Preview(isMega: boolean)
	local now = workspace:GetServerTimeNow()
	onCycle(CycleState.Shake, now + Config.Cycle.Shake, 0, isMega)
	task.delay(Config.Cycle.Shake, function()
		onCycle(CycleState.TreasureRain, now + Config.Cycle.TreasureRain, 0, false)
	end)
end

function ShakeController.Init()
	buildBlast()
end

function ShakeController.Start()
	RunService:BindToRenderStep("SnowGlobeShake", Enum.RenderPriority.Camera.Value + 1, onRender)
	Remotes.Event(Remotes.Events.CycleChanged).OnClientEvent:Connect(onCycle)
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
		blastPart.Parent = workspace.CurrentCamera
	end)
end

return ShakeController
