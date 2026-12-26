local W = require(script.Parent.Widgets)
local Catalog = require(script.Parent.Catalog)
local Road = require(script.Parent.Road)
local Mirror = require(script.Parent.Mirror)
local UI = {}
UI.__index = UI
local C = Color3.fromHex
local function panel(parent, x, y, w, h)
	local o = W.box(parent, x, y, w, h, W.bg, 14)
	o.BackgroundTransparency = 0.052
	return o
end
local function textPanel(parent, x, y, w, h, content, size, col)
	local msg = W.label(parent, x, y, w, h, content, size, col, nil, false)
	msg.TextWrapped = true
	return msg
end

local function mapView(parent, d, x, y, w, h)
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, p in d.points do
		minX, maxX = math.min(minX, p[2]), math.max(maxX, p[2])
		minZ, maxZ = math.min(minZ, p[4]), math.max(maxZ, p[4])
	end
	local scale = math.min((w - 16) / (maxX - minX), (h - 16) / (maxZ - minZ))
	local function xy(px, pz)
		return x + w * 0.5 + scale * (px - 0.5 * (minX + maxX)),
			y + h * 0.5 + scale * (pz - 0.5 * (minZ + maxZ))
	end
	local lx, ly = xy(d.start[1], d.start[3])
	for n = 1, math.ceil(d.length / 36) do
		local p = d.points[math.min(1 + n * 36, #d.points)]
		local tx, ty = xy(p[2], p[4])
		W.lineSegment(parent, lx, ly, tx, ty, 3.6, W.mint)
		lx, ly = tx, ty
	end
	for i, p in { d.start, d.goal } do
		local ax, ay = xy(p[1], p[3])
		W.box(parent, ax - 6, ay - 6, 12, 12, if i == 1 then W.white else W.yellow, 6)
		W.box(parent, ax - 2, ay - 2, 4, 4, W.panel, 2)
	end
	local dot = W.box(parent, 0, 0, 12, 12, W.mint, 6)
	W.border(dot, W.white, 2)
	return function(p)
		local a, b = xy(p.x, p.z)
		dot.Position = UDim2.fromOffset(a - 6, b - 6)
	end
end

function UI.new(player, action, hold, touch)
	local self = setmetatable({ action = action, hold = hold, touch = touch }, UI)
	local gui = Instance.new("ScreenGui")
	gui.Name = "AccidentBefree"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.AutoLocalize = false
	gui.Parent = player:WaitForChild("PlayerGui")
	self.gui = gui
	local shade = W.box(gui, 0, 0, 1, 1, W.bg)
	shade.Size = UDim2.fromScale(1, 1)
	self.shade = shade
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06),
		NumberSequenceKeypoint.new(0.31, 0.21),
		NumberSequenceKeypoint.new(0.62, 0.92),
		NumberSequenceKeypoint.new(1, 1),
	})
	gradient.Parent = shade
	local root = W.layer(gui)
	self.root = root
	self.menu = W.full(root)
	self.drive = W.full(root)
	self.overlay = W.full(root)
	self.drive.Visible = false
	self.menu.Visible = false
	self.overlay.Visible = false
	self.loading = W.pin(panel(root, 0, 0, 458, 114), 0.5, 0.5, 0, 0)
	root:GetAttributeChangedSignal("Top"):Connect(function()
		self:layout()
	end)
	W.mid(self.loading, 12, 18, 434, 36, "ACCIDENT  BEFREE", 20, W.mint)
	self.loadingLabel =
		W.mid(self.loading, 8, 57, 442, 32, "도로를 불러오고 있습니다", 17, W.text, false)
	return self
end

function UI:layout()
	local top = self.root:GetAttribute("Top") or 72
	if self.menu.Visible and self.content then
		local y = math.clamp(top - 72, 18, 44)
		W.pin(self.content, 0, 0.5, 51, y)
	end
	if self.drive.Visible and self.header then
		local e = self.header
		W.pin(e.nav, 0, 0, 24, top)
		W.pin(e.tag, 0, 0, 24, top + 108)
		W.pin(e.actions, 1, 0, -24, top)
		W.pin(e.meter, 1, 0, -24, top + 66)
		for i, b in self.checks do
			W.pin(b.box, i - 1, 0, if i == 1 then 24 else -24, top + 153)
		end
		self.mapEdge = nil
	end
end
function UI:busy(message)
	self.loading.Visible = message ~= nil
	if message then
		self.loadingLabel.Text = message
	end
end

local function logo(p)
	W.lineSegment(p, 0, 24, 12, 0, 5, W.mint)
	W.lineSegment(p, 27, 24, 17, 0, 5, W.mint)
	W.lineSegment(p, 13.5, 22, 13.5, 16, 2.8, W.mint)
	W.label(p, 42, -5, 430, 34, "ACCIDENT  BEFREE", 20, W.text)
end
function UI:selection(course, idx, practice, checkpoint, d)
	local act, p = self.action, self.menu
	self.overlay.Visible = false
	p:ClearAllChildren()
	p.Visible = true
	self.shade.Visible = true
	self.drive.Visible = false
	self.shade.BackgroundTransparency = 0
	local content = W.box(p, 0, 0, 436, 624)
	self.content = content
	self:layout()
	logo(content)
	local list = if course then Catalog.courses else Catalog.shorts
	local item = list[idx]
	for i, name in { "일반 코스", "단편 모드" } do
		local on = course == (i == 1)
		local x = (i - 1) * 218
		local tab = W.btn(content, x, 56, 218, 55, name, function()
			act("tab", i)
		end, if on then W.tint else W.panel, if on then W.mint else W.sub, 22, 8)
		tab.Name = if on then "Selected" else "Tab"
		if on then
			W.box(tab, 0, 51, 218, 4, W.mint, 2)
			W.mid(tab, 12, 8, 21, 36, "✓", 19, W.mint)
		end
	end
	local height = if course then 62 else 47
	local gap = if course then 10 else 7
	for i, desc in list do
		local chosen = i == idx
		local row = W.btn(content, 0, 136 + (i - 1) * (height + gap), 436, height, "", function()
			act("choose", i)
		end, if chosen then W.tint else W.panel)
		row.Name = desc.key
		if chosen then
			W.border(row, W.mint, 1.5)
		end
		local col = if chosen then W.mint else W.sub
		W.mid(row, 10, 0, 34, height, string.format("%02d", i), 16, col)
		W.label(
			row,
			57,
			0,
			349,
			height,
			desc.title,
			if course then 20 else 18,
			if chosen then W.white else W.sub
		)
		if chosen then
			W.mid(row, 389, 0, 40, height, "✓", 19, W.mint)
		end
	end
	if course then
		W.label(content, 0, 291, 208, 30, "출발 지점", 16, W.sub)
		W.right(
			content,
			200,
			291,
			236,
			30,
			string.format("%d / %d", checkpoint + 1, #d.checkpoints + 1),
			14,
			W.sub
		)
		W.btn(content, 0, 327, 50, 47, "‹", function()
			act("section", -1)
		end, nil, nil, 28)
		local name = if checkpoint == 0 then "처음부터" else d.checkpoints[checkpoint][2]
		local section = W.btn(content, 57, 327, 322, 47, name, function()
			act("section", 1)
		end)
		section.Name = "Section"
		W.btn(content, 386, 327, 50, 47, "›", function()
			act("section", 1)
		end, nil, nil, 28)
		for i, title in { "자유모드", "주행연습모드" } do
			local selected = (i == 2) == practice
			local b = W.btn(
				content,
				(i - 1) * 223,
				400,
				213,
				47,
				(if selected then "●   " else "○   ") .. title,
				function()
					act("practice", i == 2)
				end,
				if selected then W.tint else W.panel,
				if selected then W.mint else W.sub,
				17
			)
			if selected then
				W.border(b, W.mint)
			end
		end
		textPanel(
			content,
			0,
			456,
			436,
			54,
			if practice
				then "신호와 속도, 깜빡이, 좌우 확인을 평가합니다.\n급정거와 교차 차량에도 대비하세요."
				else "접촉 후에도 계속 운전할 수 있습니다.\n버스전용차로 침범과 경로 이탈은 실패입니다.",
			16,
			W.sub
		)
		local summary = W.pin(panel(p, 0, 0, 346, 205), 1, 1, -42, -53)
		W.label(summary, 21, 14, 190, 30, "전체 경로", 17, W.text)
		W.right(summary, 174, 14, 150, 30, string.format("%.2f km", d.length / 1000), 20, W.mint)
		local marker = mapView(summary, d, 22, 48, 302, 103)
		local initial = if checkpoint == 0 then 0 else d.checkpoints[checkpoint][1]
		local mx, _, mz = Road.sample(d.points, initial)
		marker({ x = mx, z = mz })
		W.mid(summary, 10, 156, 326, 34, item.tag, 16, W.sub, false)
	else
		textPanel(content, 0, 464, 436, 58, item.tip, 17, W.sub)
	end
	local start = W.btn(content, 0, 530, 436, 63, "", function()
		act("play")
	end, W.mint, W.ink, 22)
	start.Name = "Drive"
	W.label(start, 23, 0, 266, 63, if course then "코스 출발" else "연습 시작", 23, W.ink)
	W.right(start, 274, 0, 135, 63, if self.touch then "▶" else "ENTER   →", 17, W.ink)
	if not self.touch then
		W.label(
			content,
			0,
			604,
			436,
			21,
			if course
				then "N 모드    숫자 코스 선택    ← → 출발 지점    V 연습"
				else "N 모드 전환    ·    숫자 또는 ← → 구간 선택",
			15,
			W.sub,
			nil,
			false
		)
	end
end

function UI:pedals(p)
	for _, item in
		{
			{ 22, 519, 96, 92, "◀", "A" },
			{ 130, 519, 96, 92, "▶", "D" },
			{ 1059, 508, 90, 110, "제동", "S" },
			{ 1160, 474, 98, 144, "가속", "W" },
			{ 1059, 626, 199, 73, "급제동", "Space" },
			{ 22, 431, 204, 65, "왼쪽", "Q" },
			{ 1059, 427, 199, 65, "오른쪽", "E" },
			{ 22, 626, 96, 73, "좌깜빡이", "Z" },
			{ 130, 626, 96, 73, "우깜빡이", "X" },
			{ 240, 626, 85, 73, "비상", "F" },
		}
	do
		local key = item[6]
		local b = W.btn(
			p,
			0,
			0,
			item[3],
			item[4],
			item[5],
			nil,
			if key == "W" then W.tint else W.bg,
			if key == "Space" then W.error else W.text,
			if key == "X" or key == "Z" then 17 else 22,
			17
		)
		local side = if item[1] > 640 then 1 else 0
		W.pin(b, side, 1, item[1] + (item[3] - 1280) * side, item[2] + item[4] - 720)
		W.border(b, W.sub)
		b.BackgroundTransparency = 0.13
		b.InputBegan:Connect(function(input)
			if
				input.UserInputType == Enum.UserInputType.Touch
				or input.UserInputType == Enum.UserInputType.MouseButton1
			then
				self.hold(key, true, input)
			end
		end)
	end
end

function UI:onRoad(d, practice)
	local p, act = self.drive, self.action
	p:ClearAllChildren()
	self.overlay.Visible = false
	self.menu.Visible = false
	self.shade.Visible = false
	p.Visible = true
	local desc = Catalog.name(d.key)
	local n = panel(p, 30, 71, 388, 101)
	self.arrow = W.mid(n, 9, 4, 85, 90, "↗", 55, W.mint)
	self.nav = W.label(n, 97, 12, 283, 35, "", 24, W.text)
	self.navSub = W.label(n, 97, 52, 287, 32, "", 16, W.sub, nil, false)
	local tag = panel(p, 30, 179, 388, 36)
	self.street = W.label(tag, 15, 0, 365, 36, "", 15, W.sub, nil, false)
	if not d.length then
		self.arrow.Text = string.format("%02d", if d.stage == 7 then 6 else d.stage + 1)
		self.nav.Text = desc.title
		self.navSub.Text = desc.tag
		self.street.Text = "단편 모드"
	end
	local actions = panel(p, 995, 72, 255, 59)
	W.btn(actions, 6, 6, 80, 47, if self.touch then "시점" else "C 시점", function()
		act("view")
	end, nil, nil, 16)
	W.btn(actions, 92, 6, 69, 47, if self.touch then "다시" else "R 다시", function()
		act("reset")
	end, nil, nil, 16)
	W.btn(actions, 167, 6, 82, 47, if self.touch then "정지" else "P 정지", function()
		act("pause")
	end, nil, nil, 16)
	local meter = panel(p, 1034, 141, 216, 78)
	self.clock = W.label(meter, 16, 10, 178, 25, "", 15, W.sub)
	self.range = W.label(meter, 16, 36, 165, 32, "", 21, W.text)
	if d.length then
		local ring = W.box(meter, 142, 9, 59, 59, C("ed453c"), 31)
		W.box(ring, 6, 6, 47, 47, W.white, 25)
		self.limit = W.mid(ring, 1, 1, 57, 57, "", 26, C("19222b"))
		self.clock.Text = if practice then "주행연습" else "자유모드"
	else
		self.limit = nil
	end
	self.header = { nav = n, tag = tag, actions = actions, meter = meter }
	self.dash = W.pin(panel(p, 0, 0, 390, 101), 0.5, 1, 0, if self.touch then -21 else -68)
	local dash = self.dash
	self.blinkL = W.mid(dash, 6, 8, 54, 47, "←", 37, W.sub)
	self.blinkR = W.mid(dash, 330, 8, 54, 47, "→", 37, W.sub)
	self.speed = W.right(dash, 102, 3, 118, 62, "0", 56, W.white)
	W.label(dash, 229, 28, 80, 26, "km/h", 17, W.sub, nil, false)
	self.gear = W.mid(dash, 74, 11, 53, 47, "D1", 23, W.mint)
	self.main = W.mid(dash, 11, 68, 368, 25, "", 16, W.sub)
	self.gauge = W.box(dash, 63, 60, 264, 3, W.line, 2)
	self.gaugeFill = W.box(self.gauge, 0, 0, 0, 3, W.mint, 2)
	self.checks = {}
	for i, key in { "Q", "E" } do
		local b = panel(p, if i == 1 then 36 else 1097, 247, 147, 42)
		self.checks[i] = { box = b, line = W.box(b, 7, 36, 133, 3, W.mint, 2) }
		W.mid(b, 7, 1, 133, 32, (if i == 1 then "좌측" else "우측") .. " 확인   " .. key, 16, W.mint)
	end
	self.mirror = Mirror.new(p, d)
	self.map = nil
	if d.length then
		self.map = panel(p, 874, 238, 376, 285)
		local mapScale = Instance.new("UIScale")
		mapScale.Scale = if self.touch then 0.61 else 0.8
		self.mapScale = mapScale
		mapScale.Parent = self.map
		W.label(self.map, 22, 15, 332, 34, desc.title, 17, W.text)
		self.marker = mapView(self.map, d, 20, 53, 336, 210)
		self.map.Visible = false
		local b = W.btn(meter, 0, 0, 216, 78, "", function()
			act("map")
		end)
		b.BackgroundTransparency = 1
	end
	if self.touch then
		self:pedals(p)
	else
		local footer = W.pin(panel(p, 0, 0, 0, 51), 0.5, 1, 0, -8)
		footer.Size = UDim2.new(1, -36, 0, 51)
		local line = W.mid(
			footer,
			5,
			0,
			0,
			51,
			"W 가속    S 제동·후진    A D 조향    Q E 좌우 확인    Z X 깜빡이    F 비상등    Space 급제동    C 시점    "
				.. (if d.length then "M 지도    " else "")
				.. "P 정지    B 메뉴",
			17,
			W.text
		)
		line.Size = UDim2.new(1, -10, 1, 0)
		line.TextWrapped = true
	end
	self:layout()
	self.tip = W.pin(panel(p, 0, 0, 598, 50), 0.5, 1, 0, if self.touch then -134 else -181)
	self.tipText = W.mid(self.tip, 10, 1, 578, 48, "", 16, W.text, false)
	self.tipText.TextWrapped = true
	self.tipMsg = desc.tip
end

function UI:draw(g, d, mode, replay)
	local p, s = g.p, g.state
	local speed = math.round(math.abs(p.speed) * 3.6)
	self.speed.Text = tostring(speed)
	self.speed.TextColor3 = if d.length and speed > g.limit + 5 then W.error else W.white
	self.gear.Text = if p.speed < 0 then "R" else "D" .. p.gear
	local blink = p.blink < 0.41
	self.blinkL.TextColor3 = if (p.hazard or p.signal == -1) and blink then W.mint else W.line
	self.blinkR.TextColor3 = if (p.hazard or p.signal == 1) and blink then W.mint else W.line
	self.gaugeFill.Size = UDim2.fromScale(math.clamp(math.abs(p.power), 0, 1), 1)
	self.gaugeFill.BackgroundColor3 = if p.power < 0 then W.mint else W.white
	local eye = if math.abs(p.look) > 0.055 then 1 else mode
	local camera = ({ "운전석", "후방 추적", "탑뷰" })[eye]
	if self.eye ~= eye or self.dash ~= self.activeDash then
		self.eye, self.activeDash = eye, self.dash
		if not self.touch and eye ~= 1 then
			W.pin(self.dash, 0, 1, 19, -68)
		else
			W.pin(self.dash, 0.5, 1, 0, if self.touch then -21 else -68)
		end
	end
	local t = math.floor(g.t)
	local clock = string.format("%02d:%02d", math.floor(t / 60), t % 60)
	self.main.Text = if replay
		then "다시 보기    " .. clock
		else camera
			.. "   ·   "
			.. (if p.brake then "제동" elseif p.rpm == 0 then "EV" else "HYBRID")
			.. "   ·   "
			.. clock
	for i, b in self.checks do
		local time = if i == 1 then p.left else p.right
		b.box.Visible = time > 0 and (not d.length or g.practice)
		b.line.Size = UDim2.fromOffset(133 * time / 4, 3)
	end
	local msg = if g.t < 4.2 then self.tipMsg else nil
	if d.length then
		local nav = d.signs[Road.index(d.signs, p.s)]
		local gap = math.max(0, nav[5] - p.s)
		local ahead = if gap > 999
			then string.format("%.1f km", gap / 1000)
			else string.format("%d m", math.round(gap))
		self.arrow.Text = nav[4]
		self.nav.Text = ahead .. "  " .. nav[3]
		self.navSub.Text = nav[2]
		self.street.Text = d.roads[Road.index(d.roads, p.s)][2]
		self.limit.Text = tostring(g.limit)
		self.range.Text = string.format("%.2f km", math.max(0, d.length - p.s) / 1000)
		if self.map.Visible then
			-- Leave the active mirror and the side-check timers unobstructed.
			local side = if math.abs(p.look) > 0.19 then math.sign(p.look) else p.signal
			local edge = if side == 1 then 0 else 1
			if self.mapEdge ~= edge then
				self.mapEdge = edge
				local top = self.root:GetAttribute("Top") or 72
				if self.touch then
					self.mapScale.Scale = math.clamp((418 - top - 203) / 285, 0.36, 0.68)
				end
				W.pin(self.map, edge, 0, if edge == 1 then -24 else 24, top + 203)
			end
			self.marker(p)
		end
		if d.length - p.s < 23 then
			msg = "민트색 구역 안에서 정차하세요."
		elseif g.practice and p.over > 0.2 then
			msg = "제한속도를 확인하고 속도를 줄이세요."
		elseif g.practice and p.slow > 5 then
			msg = "주변을 확인하고 교통 흐름에 맞춰 가속하세요."
		elseif g.practice and gap < 50 and nav[3] == "우회전" then
			msg = "X  우측 깜빡이     Q · E  양쪽 확인"
		elseif g.practice and gap < 36 and nav[3] == "좌회전" then
			msg = "Z  좌측 깜빡이     Q  왼쪽 확인"
		end
	else
		local x, z = d.goal[1] - p.x, d.goal[3] - p.z
		self.range.Text = string.format("%d m", math.round(math.sqrt(x * x + z * z)))
		self.clock.Text = "도착 구역까지"
		local hint = "민트색 구역까지 주행"
		if d.key == "ThirdLane" and not s.used then
			hint = if not s.seen
				then "오른쪽 차량 확인   ·   E"
				elseif not s.passed then "전방 간격 확인   ·   S"
				else "X 깜빡이   ·   3차로 진입"
		elseif d.key == "Ramp" then
			if p.s < d.yieldAt then
				hint = string.format(
					"양보선까지 %d m   ·   본선 차량 확인",
					math.round(d.yieldAt - p.s)
				)
			else
				hint = "본선 합류 후 직진"
			end
		elseif d.key == "Crossing" and not s.entered then
			hint = if not s.stopped
				then "정지선 앞 일시정지"
				elseif not s.cleared then "횡단보도 확인"
				else "좌우 확인 후 우회전"
		elseif d.key == "Alley" or d.key == "ThirdLane" or d.key == "Crossing" then
			hint = if p.x > 9 then hint else "우회전   ·   X 깜빡이   ·   Q와 E로 양쪽 확인"
		elseif d.key == "Night" then
			hint = "급제동 후 F로 비상등 켜기"
		elseif d.key == "School" then
			hint = "횡단보도 앞 서행"
		end
		self.street.Text = hint
	end
	self.tip.Visible = msg ~= nil
	self.tipText.Text = msg or ""
	self.mirror:draw(g, d)
end

function UI:modal(g, kind)
	local parent = self.overlay
	parent:ClearAllChildren()
	parent.Visible = kind ~= nil
	if not kind then
		return
	end
	local act = self.action
	if kind == "replay" then
		W.pin(
			W.btn(parent, 0, 0, 210, 44, "다시 보기 종료   P", function()
				act("pause")
			end),
			0.5,
			0,
			0,
			17
		)
		return
	end
	local pause = kind == "pause"
	local result = g.result
	local success = result and result.ok
	local panelBg = W.full(parent, W.bg)
	panelBg.BackgroundTransparency = 0.55
	local box = W.pin(panel(parent, 0, 0, 574, 389), 0.5, 0.5, 0, 0)
	W.border(box, W.line)
	local col = if pause or success then W.mint else W.error
	W.label(box, 32, 24, 498, 32, if pause then "PAUSE" elseif success then "CLEAR" else "FAIL", 17, col)
	W.label(box, 32, 65, 508, 51, if pause then "일시정지" else result.title, 32, W.text)
	local txt = if pause then Catalog.name(g.d.key).title else result.tip
	textPanel(box, 32, 124, 510, 56, txt, 18, W.sub)
	if pause then
		W.label(
			box,
			32,
			190,
			509,
			31,
			"Q · E  좌우 확인      Z · X  방향지시등      F  비상등",
			16,
			W.sub
		)
	else
		W.label(
			box,
			32,
			190,
			510,
			31,
			string.format(
				"주행 %02d:%02d     최고 %d km/h     접촉 %d회",
				math.floor(g.t / 60),
				math.floor(g.t % 60),
				math.round(g.p.peak * 3.6),
				g.contacts
			),
			17,
			W.sub
		)
	end
	local function btn(x, y, w, text, key, primary)
		W.btn(box, x, y, w, 52, text, function()
			act(key)
		end, if primary then col else W.inactive, if primary then W.ink else W.text, 17)
	end
	if pause then
		btn(32, 244, 250, "계속 운전   P", "pause", true)
	elseif success then
		btn(32, 244, 250, "코스 선택   Enter", "menu", true)
	else
		btn(32, 244, 250, "4초 전부터   T", "rewind", true)
	end
	btn(293, 244, 249, "다시 시작   R", "reset")
	if pause then
		btn(32, 307, 250, "4초 전부터   T", "rewind")
	else
		btn(32, 307, 250, "다시 보기   P", "replay")
	end
	btn(
		293,
		307,
		249,
		if success then "4초 전부터   T" else "선택 화면   B",
		if success then "rewind" else "menu"
	)
end
return UI
