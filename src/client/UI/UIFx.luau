--!strict
-- OWNER: ui thread. Every UI motion in one place (spec 12): pop, shrink, punch, pulse, wobble, bob,
-- twinkle and rainbow loops. TweenService only. Loops return a stop function; call it when hidden.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Theme = require(script.Parent.Theme)

local UIFx = {}

-- The UIScale UIFx animates on this object (created once).
function UIFx.Scale(obj: GuiObject): UIScale
	local s = obj:FindFirstChild("FxScale") :: UIScale?
	if s then
		return s
	end
	local new = Instance.new("UIScale")
	new.Name = "FxScale"
	new.Parent = obj
	return new
end

function UIFx.Tween(obj: Instance, info: TweenInfo, goal: { [string]: any }): Tween
	local t = TweenService:Create(obj, info, goal)
	t:Play()
	return t
end

-- Appear: 0 -> 1 with Back Out. Nothing just appears.
function UIFx.Pop(obj: GuiObject, info: TweenInfo?)
	local s = UIFx.Scale(obj)
	s.Scale = 0
	obj.Visible = true
	UIFx.Tween(s, info or Theme.Tween.Pop, { Scale = 1 })
end

-- Disappear: shrink, then hide (or destroy).
function UIFx.Shrink(obj: GuiObject, destroy: boolean?)
	local s = UIFx.Scale(obj)
	local t =
		UIFx.Tween(s, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
	t.Completed:Connect(function(state)
		if state ~= Enum.PlaybackState.Completed then
			return
		end
		if destroy then
			obj:Destroy()
		else
			obj.Visible = false
		end
	end)
end

-- Counter/tick punch: jump to `size` then settle to 1.
function UIFx.Punch(obj: GuiObject, size: number?)
	local s = UIFx.Scale(obj)
	s.Scale = size or 1.15
	UIFx.Tween(s, Theme.Tween.Punch, { Scale = 1 })
end

-- Idle pulse 1.0 <-> amount (HOLD!, Gift waiting). Shares FxScale, so call stop before Pop/Shrink.
function UIFx.Pulse(obj: GuiObject, amount: number?): () -> ()
	local fx = UIFx.Scale(obj)
	fx.Scale = 1
	local t = UIFx.Tween(fx, Theme.Tween.Pulse, { Scale = amount or 1.08 })
	return function()
		t:Cancel()
		fx.Scale = 1
	end
end

-- Side-to-side rotation wobble (+-deg) for big words and the full satchel bar.
function UIFx.Wobble(obj: GuiObject, deg: number, period: number?): () -> ()
	obj.Rotation = -deg
	local t = UIFx.Tween(
		obj,
		TweenInfo.new((period or 0.5) / 2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Rotation = deg }
	)
	return function()
		t:Cancel()
		obj.Rotation = 0
	end
end

-- One quick shake, for "can't do that".
function UIFx.Nope(obj: GuiObject)
	task.spawn(function()
		for _, r in { -8, 8, -5, 5, 0 } do
			UIFx.Tween(obj, TweenInfo.new(0.04), { Rotation = r })
			task.wait(0.04)
		end
	end)
end

-- Gentle vertical bob for reveal cards (+-px).
function UIFx.Bob(obj: GuiObject, px: number): () -> ()
	local start = obj.Position
	obj.Position = start - UDim2.fromOffset(0, px)
	local t = UIFx.Tween(obj, Theme.Tween.Bob, { Position = start + UDim2.fromOffset(0, px) })
	return function()
		t:Cancel()
		obj.Position = start
	end
end

-- Spins a gradient's rotation 360 degrees per `period` seconds (rainbow strokes). Runs only while visible.
function UIFx.Spin(gradient: UIGradient, period: number, watch: GuiObject): () -> ()
	local conn = RunService.RenderStepped:Connect(function(dt)
		if watch.Visible and watch:IsDescendantOf(game) then
			gradient.Rotation = (gradient.Rotation + 360 * dt / period) % 360
		end
	end)
	return function()
		conn:Disconnect()
	end
end

-- Slides a gradient's offset -1 -> 1 per `period` seconds (Aurora shimmer).
function UIFx.Slide(gradient: UIGradient, period: number, watch: GuiObject): () -> ()
	local t = 0
	local conn = RunService.RenderStepped:Connect(function(dt)
		if watch.Visible and watch:IsDescendantOf(game) then
			t = (t + dt / period) % 1
			gradient.Offset = Vector2.new(t * 2 - 1, 0)
		end
	end)
	return function()
		conn:Disconnect()
	end
end

-- Four-point twinkle stars around important buttons (spec 5). Made from two thin rotated bars.
function UIFx.Twinkle(parent: GuiObject, count: number?): () -> ()
	local stars = {}
	local spots = { Vector2.new(0.08, 0.1), Vector2.new(0.92, 0.22), Vector2.new(0.85, 0.9) }
	for i = 1, count or 3 do
		local star = Instance.new("Frame")
		star.Name = "Twinkle"
		star.BackgroundTransparency = 1
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		star.Position = UDim2.fromScale(spots[i].X, spots[i].Y)
		star.Size = UDim2.fromOffset(18, 18)
		star.ZIndex = 6
		for _, rot in { 0, 90 } do
			local bar = Instance.new("Frame")
			bar.BackgroundColor3 = Color3.new(1, 1, 1)
			bar.BorderSizePixel = 0
			bar.AnchorPoint = Vector2.new(0.5, 0.5)
			bar.Position = UDim2.fromScale(0.5, 0.5)
			bar.Size = UDim2.new(0, 4, 1, 0)
			bar.Rotation = rot
			bar.ZIndex = 6
			Theme.Corner(bar, UDim.new(1, 0))
			bar.Parent = star
		end
		star.Rotation = 45
		local s = UIFx.Scale(star)
		s.Scale = 0
		star.Parent = parent
		table.insert(stars, star)
	end
	local alive = true
	task.spawn(function()
		while alive do
			for i, star in stars do
				if not alive then
					break
				end
				task.delay((i - 1) * 0.35, function()
					if alive and star.Parent then
						local s = UIFx.Scale(star)
						local up = UIFx.Tween(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 })
						up.Completed:Wait()
						UIFx.Tween(s, TweenInfo.new(0.3), { Scale = 0 })
					end
				end)
			end
			task.wait(1.5)
		end
	end)
	return function()
		alive = false
		for _, star in stars do
			star:Destroy()
		end
	end
end

-- Counts a NumberValue-backed label up over 0.4 s (spec 9). Returns a setter.
function UIFx.Counter(label: TextLabel, format: (number) -> string, onTick: (() -> ())?): (number) -> ()
	local value = Instance.new("NumberValue")
	value.Parent = label
	local lastShown = ""
	value.Changed:Connect(function(v)
		local text = format(math.floor(v + 0.5))
		if text ~= lastShown then
			lastShown = text
			label.Text = text
		end
	end)
	local first = true
	return function(target: number)
		if first then
			first = false
			value.Value = target
			label.Text = format(target)
			return
		end
		if target > value.Value and onTick then
			onTick()
		end
		UIFx.Tween(value, Theme.Tween.Count, { Value = target })
	end
end

return UIFx
