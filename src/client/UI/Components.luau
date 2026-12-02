--!strict
-- OWNER: ui thread. The building blocks every screen uses: Label, Button, Bar, Chip, Panel, Tabs.
-- Recipes follow the UI spec sections 5 and 6. Every button squishes, bounces and plays a sound hook.

local Theme = require(script.Parent.Theme)
local UIFx = require(script.Parent.UIFx)
local Icons = require(script.Parent.Icons)
local Sound = require(script.Parent.Sound)
local Root = require(script.Parent.Root)

local C = {}

type Props = { [string]: any }

local function place(obj: GuiObject, p: Props)
	obj.Size = p.Size or obj.Size
	obj.Position = p.Position or obj.Position
	obj.AnchorPoint = p.AnchorPoint or obj.AnchorPoint
	if p.LayoutOrder then
		obj.LayoutOrder = p.LayoutOrder
	end
	if p.ZIndex then
		obj.ZIndex = p.ZIndex
	end
	if p.Name then
		obj.Name = p.Name
	end
	if p.Visible ~= nil then
		obj.Visible = p.Visible
	end
end

-- White Fredoka text with an Ink stroke. p.Dark = Ink text without stroke (on light panels).
function C.Label(p: Props): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = "Label"
	l.BackgroundTransparency = 1
	l.FontFace = p.Font or Theme.Fonts.Main
	l.Text = p.Text or ""
	l.TextColor3 = p.Color or (if p.Dark then Theme.Colors.Ink else Theme.Colors.Snow)
	l.TextScaled = true
	l.TextWrapped = p.Wrap == true
	l.TextXAlignment = p.XAlign or Enum.TextXAlignment.Center
	l.TextYAlignment = p.YAlign or Enum.TextYAlignment.Center
	l.RichText = p.Rich == true
	l.Size = UDim2.fromScale(1, 1)
	l.ZIndex = 4
	place(l, p)
	local max = Instance.new("UITextSizeConstraint")
	max.MaxTextSize = p.TextSize or Theme.Text.Hud
	max.MinTextSize = math.min(p.MinText or 9, max.MaxTextSize)
	max.Parent = l
	if not p.Dark and p.Stroke ~= false then
		Theme.Stroke(l, p.Stroke or Theme.Sizes.TextStroke)
	end
	l.Parent = p.Parent
	return l
end

-- Drop shadow behind a shape (spec: Ink @ 0.45, +6 px).
function C.Shadow(target: GuiObject, offset: number?, radius: UDim?): Frame
	local sh = Instance.new("Frame")
	sh.Name = "Shadow"
	sh.BackgroundColor3 = Theme.Colors.Ink
	sh.BackgroundTransparency = Theme.ShadeTransparency
	sh.BorderSizePixel = 0
	sh.Size = UDim2.fromScale(1, 1)
	sh.Position = UDim2.fromOffset(0, offset or Theme.Sizes.Shadow)
	sh.ZIndex = 0
	Theme.Corner(sh, radius)
	sh.Parent = target
	return sh
end

-- A transparent holder with a shadow behind and a glossy face on top (children render above their
-- parent in Roblox, so the shadow must be a sibling of the face). Returns (holder, face).
function C.Shaped(grad: Theme.Grad, radius: UDim, stroke: number, shadowOffset: number): (Frame, Frame)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	C.Shadow(holder, shadowOffset, radius)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromScale(1, 1)
	face.ZIndex = 1
	Theme.Fill(face, grad)
	Theme.Corner(face, radius)
	Theme.Stroke(face, stroke)
	face.Parent = holder
	return holder, face
end

export type Button = {
	Root: Frame,
	Face: TextButton,
	Label: TextLabel?,
	Icon: GuiObject?,
	Enabled: boolean,
	SetKind: (Button, string) -> (),
	SetText: (Button, string) -> (),
	SetEnabled: (Button, boolean) -> (),
	Show: (Button) -> (),
	Hide: (Button) -> (),
}

--[[ Chunky glossy button.
	p.Kind: Theme.Buttons key (Sky, Mint, Berry, Grape, Sun, Close, Disabled)
	p.Text, p.TextSize, p.Size, p.Position, p.AnchorPoint, p.Parent, p.Name, p.LayoutOrder
	p.Round: circle. p.Radius: UDim. p.Icon: Icons kind, poking out top-left (or centred with p.IconOnly)
	p.Caption: small label under the button (HUD side buttons). p.OnClick: fn. p.Sound: hook name (default Click)
	p.StrokeSize: outline thickness (default 4) ]]
function C.Button(p: Props): Button
	local kind = p.Kind or "Sky"
	local radius = p.Radius or (if p.Round then UDim.new(1, 0) else UDim.new(0.3, 0))

	local root = Instance.new("Frame")
	root.Name = p.Name or "Button"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromOffset(140, 52)
	place(root, p)

	local shadow = C.Shadow(root, Theme.Sizes.Shadow, radius)

	local face = Instance.new("TextButton")
	face.Name = "Face"
	face.Text = ""
	face.AutoButtonColor = false
	face.Size = UDim2.fromScale(1, 1)
	face.ZIndex = 1
	face.Selectable = true
	Theme.Fill(face, Theme.Buttons[kind] or Theme.Buttons.Sky)
	Theme.Corner(face, radius)
	Theme.Stroke(face, p.StrokeSize or Theme.Sizes.Stroke)
	Theme.Shine(face, p.Round)
	face.Parent = root

	local self = { Root = root, Face = face, Enabled = true } :: any
	self._kind = kind

	if p.Icon then
		local icon
		if p.IconOnly then
			icon = Icons.Make(p.Icon, UDim2.fromScale(0.62, 0.62))
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.fromScale(0.5, 0.5)
		else
			-- 1.25x button height, anchored left, poking out the top-left (spec 5).
			icon = Icons.Make(p.Icon, UDim2.fromScale(1.25, 1.25))
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.Position = UDim2.new(0, 6, 0.35, 0)
			local aspect = icon:FindFirstChildOfClass("UIAspectRatioConstraint")
				or Instance.new("UIAspectRatioConstraint")
			aspect.DominantAxis = Enum.DominantAxis.Height
			aspect.Parent = icon
		end
		icon.ZIndex = 5
		icon.Parent = face
		self.Icon = icon
	end

	if p.Text then
		local pad = if p.Icon and not p.IconOnly then 0.18 else 0.06
		self.Label = C.Label({
			Text = p.Text,
			TextSize = p.TextSize or Theme.Text.Button,
			Size = UDim2.new(1 - pad - 0.06, 0, 0.72, 0),
			Position = UDim2.fromScale(pad, 0.14),
			Parent = face,
			ZIndex = 4,
			Rich = p.Rich,
		})
	end

	if p.Caption then
		C.Label({
			Name = "Caption",
			Text = p.Caption,
			TextSize = Theme.Text.Small,
			Size = UDim2.new(1.3, 0, 0, 20),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 2),
			Parent = root,
			ZIndex = 5,
		})
	end

	local fx = UIFx.Scale(root)
	local hovering = false
	face.MouseEnter:Connect(function()
		if self.Enabled and not Root.IsTouch() then
			hovering = true
			UIFx.Tween(fx, Theme.Tween.Hover, { Scale = 1.05 })
			Sound.Play(Sound.Names.Hover)
		end
	end)
	face.MouseLeave:Connect(function()
		hovering = false
		UIFx.Tween(fx, Theme.Tween.PressOut, { Scale = 1 })
		UIFx.Tween(shadow, Theme.Tween.PressOut, { Position = UDim2.fromOffset(0, Theme.Sizes.Shadow) })
	end)
	face.MouseButton1Down:Connect(function()
		if not self.Enabled then
			return
		end
		UIFx.Tween(fx, Theme.Tween.PressIn, { Scale = 0.92 })
		UIFx.Tween(shadow, Theme.Tween.PressIn, { Position = UDim2.fromOffset(0, 2) })
	end)
	face.MouseButton1Up:Connect(function()
		UIFx.Tween(fx, Theme.Tween.PressOut, { Scale = if hovering then 1.05 else 1 })
		UIFx.Tween(shadow, Theme.Tween.PressOut, { Position = UDim2.fromOffset(0, Theme.Sizes.Shadow) })
	end)
	face.Activated:Connect(function()
		if not self.Enabled then
			Sound.Play(Sound.Names.Error)
			UIFx.Nope(root)
			if p.OnDisabledClick then
				p.OnDisabledClick()
			end
			return
		end
		Sound.Play(p.Sound or Sound.Names.Click)
		if p.OnClick then
			p.OnClick()
		end
	end)

	function self.SetKind(_: any, k: string)
		self._kind = k
		Theme.Fill(face, Theme.Buttons[k] or Theme.Buttons.Sky)
	end
	function self.SetText(_: any, t: string)
		if self.Label then
			self.Label.Text = t
		end
	end
	function self.SetEnabled(_: any, on: boolean)
		self.Enabled = on
		Theme.Fill(face, Theme.Buttons[if on then self._kind else "Disabled"] or Theme.Buttons.Sky)
	end
	function self.Show(_: any)
		if not root.Visible then
			UIFx.Pop(root)
		end
	end
	function self.Hide(_: any)
		if root.Visible then
			UIFx.Shrink(root)
		end
	end

	root.Parent = p.Parent
	return self :: Button
end

-- A glossy pill that holds an icon and a number/word (coins, pity, streak).
-- Returns (holder, label); the glossy face is holder.Face.
function C.Chip(p: Props): (Frame, TextLabel)
	local holder, f =
		C.Shaped(p.Grad or Theme.Buttons.Track, UDim.new(1, 0), p.StrokeSize or Theme.Sizes.Stroke, 4)
	holder.Name = p.Name or "Chip"
	holder.Size = UDim2.fromOffset(170, 50)
	place(holder, p)
	if p.Shine ~= false then
		Theme.Shine(f)
	end
	local iconPad = 0
	if p.Icon then
		local icon = Icons.Make(p.Icon, UDim2.fromScale(1.15, 1.15))
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.new(0, 4, 0.5, 0)
		local aspect = icon:FindFirstChildOfClass("UIAspectRatioConstraint")
			or Instance.new("UIAspectRatioConstraint")
		aspect.DominantAxis = Enum.DominantAxis.Height
		aspect.Parent = icon
		icon.ZIndex = 5
		icon.Parent = f
		iconPad = p.IconPad or 0.22
	end
	local label = C.Label({
		Text = p.Text or "",
		TextSize = p.TextSize or Theme.Text.Hud,
		Color = p.TextColor,
		Size = UDim2.new(1 - iconPad - 0.08, 0, 0.74, 0),
		Position = UDim2.fromScale(iconPad + 0.04, 0.13),
		Parent = f,
	})
	holder.Parent = p.Parent
	return holder, label
end

export type Bar = {
	Root: Frame,
	Face: Frame,
	Fill: Frame,
	Label: TextLabel,
	Set: (Bar, number) -> (),
	SetGrad: (Bar, Theme.Grad) -> (),
}

-- Progress bar: Ink track, glossy fill, centred text (satchel, Golden Globe).
function C.Bar(p: Props): Bar
	local holder, f = C.Shaped(Theme.Buttons.Track, UDim.new(1, 0), Theme.Sizes.Stroke, 4)
	holder.Name = p.Name or "Bar"
	holder.Size = UDim2.fromOffset(260, 34)
	place(holder, p)

	local clip = Instance.new("Frame")
	clip.Name = "Clip"
	clip.BackgroundTransparency = 1
	clip.Size = UDim2.new(1, -6, 1, -6)
	clip.Position = UDim2.fromOffset(3, 3)
	clip.ZIndex = 2
	clip.Parent = f

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 2
	Theme.Fill(fill, p.Grad or { Top = Theme.Colors.Flake, Bottom = Color3.fromHex("#2FA6E8") })
	Theme.Corner(fill, UDim.new(1, 0))
	Theme.Shine(fill)
	fill.Parent = clip

	local iconPad = 0
	if p.Icon then
		local icon = Icons.Make(p.Icon, UDim2.fromScale(1.3, 1.3))
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.new(0, 2, 0.5, 0)
		local aspect = icon:FindFirstChildOfClass("UIAspectRatioConstraint")
			or Instance.new("UIAspectRatioConstraint")
		aspect.DominantAxis = Enum.DominantAxis.Height
		aspect.Parent = icon
		icon.ZIndex = 5
		icon.Parent = f
		iconPad = 0.1
	end

	local label = C.Label({
		Text = p.Text or "",
		TextSize = p.TextSize or Theme.Text.Hud,
		Size = UDim2.new(1 - iconPad - 0.06, 0, 0.8, 0),
		Position = UDim2.fromScale(iconPad + 0.03, 0.1),
		Parent = f,
		ZIndex = 5,
	})

	local self = { Root = holder, Face = f, Fill = fill, Label = label } :: any
	function self.Set(_: any, alpha: number)
		alpha = math.clamp(alpha, 0, 1)
		-- Never thinner than the rounded ends, so an almost-empty bar still looks like a bar.
		local size = if alpha <= 0 then UDim2.fromScale(0, 1) else UDim2.new(alpha, 0, 1, 0)
		fill.Visible = alpha > 0
		UIFx.Tween(fill, Theme.Tween.Count, { Size = size })
	end
	function self.SetGrad(_: any, grad: Theme.Grad)
		Theme.Fill(fill, grad)
	end
	holder.Parent = p.Parent
	return self :: Bar
end

-- A white rounded card with a thin InnerLine stroke (cards inside panels).
function C.Card(p: Props): Frame
	local f = Instance.new("Frame")
	f.Name = p.Name or "Card"
	place(f, p)
	Theme.Fill(f, p.Grad or Theme.Buttons.White)
	Theme.Corner(f, UDim.new(0, 14))
	Theme.Stroke(f, p.StrokeSize or 2, p.StrokeColor or Theme.Colors.InnerLine)
	if p.Padding then
		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, p.Padding)
		pad.PaddingBottom = UDim.new(0, p.Padding)
		pad.PaddingLeft = UDim.new(0, p.Padding)
		pad.PaddingRight = UDim.new(0, p.Padding)
		pad.Parent = f
	end
	f.Parent = p.Parent
	return f
end

function C.List(
	parent: Instance,
	dir: Enum.FillDirection,
	padding: number,
	hAlign: any?,
	vAlign: any?
): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = dir
	l.Padding = UDim.new(0, padding)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.HorizontalAlignment = hAlign or Enum.HorizontalAlignment.Center
	l.VerticalAlignment = vAlign or Enum.VerticalAlignment.Top
	l.Parent = parent
	return l
end

------------------------------------------------------------------------
-- Panels (one open at a time; spec rule 6)

export type Panel = {
	Gui: ScreenGui,
	Card: Frame, -- the glossy face; put content in Body
	Body: Frame,
	Title: TextLabel,
	IsOpen: boolean,
	Open: (Panel) -> (),
	Close: (Panel) -> (),
	Toggle: (Panel) -> (),
	OnOpen: (() -> ())?,
	OnClose: (() -> ())?,
}

local openPanel: Panel? = nil

-- p.Name, p.Title, p.Kind (ribbon colour), p.Icon
function C.Panel(p: Props): Panel
	local gui, root = Root.Screen(p.Name or "Panel", 30, true)
	gui.Enabled = false

	local dim = Instance.new("TextButton")
	dim.Name = "Dim"
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BackgroundColor3 = Theme.Colors.DimColor
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Size = UDim2.fromScale(1, 1)
	dim.Selectable = false
	dim.Parent = root

	local holder, card =
		C.Shaped(Theme.Buttons.Frost, UDim.new(0, 22), Theme.Sizes.PanelStroke, Theme.Sizes.PanelShadow)
	holder.Name = "Card"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.new(0.5, 0, 0.5, 14)
	holder.Size = UDim2.fromScale(0.86, 0.88)
	holder.ZIndex = 2
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1.55
	aspect.Parent = holder
	local maxSize = Instance.new("UISizeConstraint")
	maxSize.MaxSize = Vector2.new(900, 580)
	maxSize.Parent = holder
	holder.Parent = root

	-- Header ribbon: 60% wide pill straddling the top edge.
	local ribbonHolder, ribbon =
		C.Shaped(Theme.Buttons[p.Kind or "Sky"], UDim.new(1, 0), Theme.Sizes.Stroke, 5)
	ribbonHolder.Name = "Ribbon"
	ribbonHolder.AnchorPoint = Vector2.new(0.5, 0.5)
	ribbonHolder.Position = UDim2.fromScale(0.5, 0)
	ribbonHolder.Size = UDim2.new(0.6, 0, 0, 52)
	ribbonHolder.ZIndex = 6
	Theme.Shine(ribbon)
	ribbonHolder.Parent = card
	local title = C.Label({
		Text = p.Title or "",
		TextSize = Theme.Text.Title,
		Stroke = Theme.Sizes.TitleStroke,
		Size = UDim2.fromScale(0.72, 0.78),
		Position = UDim2.fromScale(0.2, 0.11),
		Parent = ribbon,
		ZIndex = 7,
	})
	if p.Icon then
		local icon = Icons.Make(p.Icon, UDim2.fromScale(1.35, 1.35))
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.new(0, 10, 0.4, 0)
		local a = icon:FindFirstChildOfClass("UIAspectRatioConstraint")
			or Instance.new("UIAspectRatioConstraint")
		a.DominantAxis = Enum.DominantAxis.Height
		a.Parent = icon
		icon.ZIndex = 8
		icon.Parent = ribbon
	end

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(16, 34)
	body.Size = UDim2.new(1, -32, 1, -48)
	body.ZIndex = 3
	body.Parent = card

	local self = { Gui = gui, Card = card, Body = body, Title = title, IsOpen = false } :: any

	local closeBtn = C.Button({
		Name = "Close",
		Kind = "Close",
		Text = "X",
		TextSize = 30,
		Radius = UDim.new(0, 14),
		Size = UDim2.fromOffset(Theme.Sizes.Close, Theme.Sizes.Close),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 6),
		Parent = card,
		ZIndex = 9,
		Sound = Sound.Names.Close,
		OnClick = function()
			self:Close()
		end,
	})
	closeBtn.Root.ZIndex = 9

	local cardScale = UIFx.Scale(holder)

	function self.Open(_: any)
		if self.IsOpen then
			return
		end
		if openPanel and openPanel ~= self then
			openPanel:Close()
		end
		openPanel = self
		self.IsOpen = true
		gui.Enabled = true
		dim.BackgroundTransparency = 1
		UIFx.Tween(dim, Theme.Tween.Dim, { BackgroundTransparency = Theme.DimTransparency })
		cardScale.Scale = 0.85
		UIFx.Tween(cardScale, Theme.Tween.PanelIn, { Scale = 1 })
		Sound.Play(Sound.Names.Open)
		if self.OnOpen then
			task.spawn(self.OnOpen)
		end
	end

	function self.Close(_: any)
		if not self.IsOpen then
			return
		end
		self.IsOpen = false
		if openPanel == self then
			openPanel = nil
		end
		UIFx.Tween(dim, Theme.Tween.PanelOut, { BackgroundTransparency = 1 })
		local t = UIFx.Tween(cardScale, Theme.Tween.PanelOut, { Scale = 0.9 })
		t.Completed:Connect(function()
			if not self.IsOpen then
				gui.Enabled = false
			end
		end)
		if self.OnClose then
			task.spawn(self.OnClose)
		end
	end

	function self.Toggle(_: any)
		if self.IsOpen then
			self:Close()
		else
			self:Open()
		end
	end

	dim.Activated:Connect(function()
		Sound.Play(Sound.Names.Close)
		self:Close()
	end)

	return self :: Panel
end

function C.CloseAllPanels()
	if openPanel then
		openPanel:Close()
	end
end

------------------------------------------------------------------------
-- Tabs: a row of small pills; active = Sky, others white with Ink text.

export type Tabs = {
	Root: Frame,
	Select: (Tabs, string) -> (),
	Selected: string?,
	Buttons: { [string]: Button },
}

function C.Tabs(p: Props): Tabs
	local row = Instance.new("Frame")
	row.Name = p.Name or "Tabs"
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 40)
	place(row, p)
	C.List(
		row,
		Enum.FillDirection.Horizontal,
		10,
		Enum.HorizontalAlignment.Center,
		Enum.VerticalAlignment.Center
	)
	local self = { Root = row, Buttons = {} } :: any
	for i, item in p.Items do
		local b = C.Button({
			Name = item.Id,
			Kind = "White",
			Text = item.Text,
			TextSize = 18,
			Icon = item.Icon,
			Size = UDim2.fromOffset(item.Width or 150, 38),
			LayoutOrder = i,
			Parent = row,
			OnClick = function()
				self:Select(item.Id)
			end,
		})
		self.Buttons[item.Id] = b
	end
	function self.Select(_: any, id: string)
		self.Selected = id
		for bid, b in self.Buttons do
			local active = bid == id
			b:SetKind(if active then "Sky" else "White")
			if b.Label then
				b.Label.TextColor3 = if active then Theme.Colors.Snow else Theme.Colors.Ink
				local stroke = b.Label:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Enabled = active
				end
			end
		end
		if p.OnSelect then
			p.OnSelect(id)
		end
	end
	row.Parent = p.Parent
	return self :: Tabs
end

return C
