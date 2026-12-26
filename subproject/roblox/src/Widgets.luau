local W = {}
local C = Color3.fromHex
W.bg = C("0b1821")
W.panel = C("112631")
W.inactive = C("213743")
W.text = C("f0f6fa")
W.sub = C("bcced5")
W.mint = C("7ff1ce")
W.tint = C("173d3c")
W.line = C("35505a")
W.yellow = C("ffcc73")
W.error = C("ff876b")
W.ink = C("0a2926")
W.white = C("ffffff")
local function base(parent, class, x, y, w, h, bg, radius)
	local o = Instance.new(class)
	o.BorderSizePixel = 0
	o.Size = UDim2.fromOffset(w, h)
	o.Position = UDim2.fromOffset(x, y)
	o.BackgroundTransparency = if bg then 0 else 1
	if bg then
		o.BackgroundColor3 = bg
	end
	if radius then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, radius)
		corner.Parent = o
	end
	o.Parent = parent
	return o
end
function W.box(parent, x, y, w, h, bg, r)
	return base(parent, "Frame", x, y, w, h, bg, r)
end
function W.border(parent, c, n)
	local edge = Instance.new("UIStroke")
	edge.Color = c or W.line
	edge.Thickness = n or 1
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Parent = parent
	return edge
end
local function content(obj, s, size, col, align, bold)
	obj.Text = s
	obj.Font = if bold == false then Enum.Font.GothamMedium else Enum.Font.GothamBold
	obj.TextXAlignment = align or Enum.TextXAlignment.Left
	obj.TextColor3 = col or W.text
	obj.TextSize = if size <= 24 then size + 3 else size
	obj.AutoLocalize = false
	return obj
end
function W.label(p, x, y, w, h, s, size, col, align, bold)
	return content(base(p, "TextLabel", x, y, w, h), s, size, col, align, bold)
end
function W.mid(p, x, y, w, h, s, size, col, bold)
	return W.label(p, x, y, w, h, s, size, col, Enum.TextXAlignment.Center, bold)
end
function W.right(p, x, y, w, h, s, size, col, bold)
	return W.label(p, x, y, w, h, s, size, col, Enum.TextXAlignment.Right, bold)
end
function W.btn(p, x, y, w, h, s, fn, bg, col, size, r)
	local o = content(
		base(p, "TextButton", x, y, w, h, bg or W.inactive, r or 9),
		s,
		size or 18,
		col or W.text,
		Enum.TextXAlignment.Center
	)
	o.AutoButtonColor = true
	if fn then
		o.Activated:Connect(fn)
	end
	return o
end
function W.lineSegment(p, x1, y1, x2, y2, h, color)
	local dx, dy = x2 - x1, y2 - y1
	local obj =
		W.box(p, (x1 + x2) / 2, (y1 + y2) / 2, math.sqrt(dx * dx + dy * dy) + h * 0.55, h, color, h / 2)
	obj.AnchorPoint = Vector2.new(0.5, 0.5)
	obj.Rotation = math.deg(math.atan2(dy, dx))
	return obj
end
function W.full(parent, color)
	local o = W.box(parent, 0, 0, 0, 0, color)
	o.Size = UDim2.fromScale(1, 1)
	return o
end
function W.pin(o, ax, ay, x, y)
	o.AnchorPoint = Vector2.new(ax, ay)
	o.Position = UDim2.new(ax, x, ay, y)
	return o
end
function W.layer(parent)
	local o = W.box(parent, 0, 0, 1280, 720)
	o.AnchorPoint = Vector2.new(0.5, 0.5)
	o.Position = UDim2.fromScale(0.5, 0.5)
	local scale = Instance.new("UIScale")
	scale.Parent = o
	local function size()
		local v = parent.AbsoluteSize
		if v.X <= 0 or v.Y <= 0 then
			return
		end
		local s = math.min(v.X / 992, v.Y / 720, 1.72)
		o.Size = UDim2.fromOffset(v.X / s, v.Y / s)
		scale.Scale = s
		o:SetAttribute("Top", math.max(72, math.ceil(64 / s)))
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(size)
	size()
	return o
end
return W
