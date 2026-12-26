local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Actions = game:GetService("ContextActionService")
local Gui = game:GetService("GuiService")
local player = Players.LocalPlayer
-- There is no shared in-world avatar or multiplayer scoreboard in this place.
-- Keep Roblox's own menu, and free the driving view and Tab shortcut.
local core = game:GetService("StarterGui")
for _, kind in
	{ Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health }
do
	core:SetCoreGuiEnabled(kind, false)
end
-- TextChatService also draws its own welcome text on the first spawn.
local chat = game:GetService("TextChatService")
local function hideChat(child)
	if child:IsA("ChatWindowConfiguration") or child:IsA("ChatInputBarConfiguration") then
		child.Enabled = false
	end
end
chat.ChildAdded:Connect(hideChat)
for _, child in chat:GetChildren() do
	hideChat(child)
end
local scripts = game:GetService("ReplicatedStorage"):WaitForChild("Drive")
if not game:IsLoaded() then
	game.Loaded:Wait()
end
local Catalog = require(scripts:WaitForChild("Catalog"))
local Session = require(scripts:WaitForChild("Session"))
local View = require(scripts:WaitForChild("View"))
local UI = require(scripts:WaitForChild("UI"))
local Sound = require(scripts:WaitForChild("Sound"))
local Restart = require(scripts:WaitForChild("Restart"))
local view = View.new()
local audio = Sound.new()
local touch = Input.TouchEnabled and not Input.KeyboardEnabled
local keys, held = {}, {}
local mode = "Loading"
local g, ui
local course = true
local courseIndex, shortIndex, checkpoint, camera = 1, 1, 0, 1
local practice = false
local current = Catalog.courses[1].key
local record, playTime, accum = nil, 0, 0
local lastCamera = 1
local activeLoad = 0
local restart = Restart.new()
local function cancelRestart(source)
	if restart:cancel(source) then
		ui:restartProgress(0)
	end
end
local function startRestart(source)
	local blocked = keys.Q or keys.E or Gui.MenuIsOpen or Input:GetFocusedTextBox()
	restart:press(source, mode, blocked, os.clock())
end
local function bindRestart(button)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			startRestart("Mouse")
		elseif input.UserInputType == Enum.UserInputType.Touch then
			startRestart(input)
		end
	end)
	button.MouseLeave:Connect(function()
		cancelRestart("Mouse")
	end)
end
local function clear()
	cancelRestart()
	table.clear(keys)
	table.clear(held)
	accum = 0
end
local function status(state)
	mode = state
	clear()
	ui.gui:SetAttribute("State", mode)
	ui.gui:SetAttribute("Map", current)
	ui.gui:SetAttribute("Practice", practice)
	if mode ~= "Driving" then
		audio:mute()
	end
end
local function selection()
	local idx = if course then courseIndex else shortIndex
	local row = if course then Catalog.courses[idx] else Catalog.shorts[idx]
	current = row.key
	return idx, Catalog.load(current)
end
local function ready(d, s, preview)
	activeLoad += 1
	local sequence = activeLoad
	status("Loading")
	ui:busy("도로를 불러오고 있습니다")
	ui:modal(g, nil)
	view:reset(d)
	g = Session.new(d, practice, s, math.random(1, 1000000))
	view:draw(g, camera, preview)
	task.spawn(function()
		local ok = view:load(g.p)
		if sequence ~= activeLoad then
			return
		end
		if not ok then
			ui:busy("주변 도로를 다시 불러오고 있습니다")
			ok = view:load(g.p)
		end
		if sequence ~= activeLoad then
			return
		end
		ui:busy(nil)
		if preview then
			status("Menu")
			ui:selection(course, if course then courseIndex else shortIndex, practice, checkpoint, d)
		else
			ui:onRoad(d, practice)
			bindRestart(ui.restartButton)
			-- Populate the map and instruments before the first playable frame.
			ui:draw(g, d, camera, false, view.own)
			if not ok then
				g:fail(
					"도로 로딩 지연",
					"주변 도로를 불러오지 못했습니다. 다시 시작 버튼을 눌러 주세요."
				)
				status("Result")
				ui:modal(g, "result")
			else
				status("Driving")
			end
		end
	end)
end
local function showMenu()
	if mode == "Replay" then
		camera = lastCamera
	end
	local idx, d = selection()
	local s = 0
	if d.length then
		if checkpoint > 0 then
			s = d.checkpoints[checkpoint][1]
		elseif d.key == "Station" then
			s = d.markers[6] - 21
		else
			s = 65
		end
	end
	ui:selection(course, idx, practice, checkpoint, d)
	ready(d, s, true)
end
local function begin()
	if mode == "Replay" then
		camera = lastCamera
	end
	local _, d = selection()
	local at = if d.length and checkpoint > 0 then d.checkpoints[checkpoint][1] else 0
	ready(d, at, false)
end
local function action(name, value)
	if mode == "Loading" then
		return
	end
	if name == "menu" then
		showMenu()
		return
	end
	if mode == "Menu" then
		if name == "play" then
			begin()
		elseif name == "tab" and course ~= (value == 1) then
			course = value == 1
			showMenu()
		elseif name == "choose" then
			if course and Catalog.courses[value] then
				courseIndex = value
				checkpoint = 0
				showMenu()
			elseif not course and Catalog.shorts[value] then
				shortIndex = value
				showMenu()
			end
		elseif name == "practice" then
			practice = value
			ui.gui:SetAttribute("Practice", practice)
			ui:selection(course, courseIndex, practice, checkpoint, g.d)
		elseif name == "section" then
			if course then
				checkpoint = (checkpoint + value) % (#g.d.checkpoints + 1)
			else
				shortIndex = (shortIndex + value - 1) % #Catalog.shorts + 1
			end
			showMenu()
		end
		return
	end
	if name == "reset" and (mode == "Paused" or mode == "Result") then
		begin()
	elseif name == "rewind" then
		if mode == "Replay" then
			camera = lastCamera
		end
		g:rewind(4)
		ui:modal(g, nil)
		status("Driving")
		view:focus(g.p)
	elseif name == "view" and (mode == "Driving" or mode == "Replay") then
		camera = value or camera % 3 + 1
	elseif name == "map" and mode == "Driving" and ui.map then
		ui.map.Visible = not ui.map.Visible
	elseif name == "replay" or name == "pause" and mode == "Result" then
		record, playTime = g.frames[1], g.frames[1].t
		status("Replay")
		ui:modal(g, "replay")
		lastCamera, camera = camera, 3
	elseif name == "pause" then
		if mode == "Replay" then
			camera = lastCamera
			status("Result")
			ui:modal(g, "result")
		elseif mode == "Driving" then
			status("Paused")
			ui:modal(g, "pause")
		elseif mode == "Paused" then
			status("Driving")
			ui:modal(g, nil)
		end
	elseif name == "signal" and mode == "Driving" then
		g:signal(value)
	elseif name == "horn" and mode == "Driving" then
		audio:horn()
	end
end

local numbers = { One = 1, Two = 2, Three = 3, Four = 4, Five = 5, Six = 6 }
local function down(key)
	if mode == "Loading" then
		return
	end
	if key == "Return" or key == "KeypadEnter" then
		if mode == "Menu" then
			action("play")
		elseif mode == "Paused" or mode == "Replay" then
			action("pause")
		elseif mode == "Result" then
			action(if g.result.ok then "menu" else "rewind")
		end
	elseif mode == "Menu" then
		if numbers[key] then
			action("choose", numbers[key])
		elseif key == "N" then
			action("tab", if course then 2 else 1)
		elseif key == "Left" or key == "Right" then
			action("section", if key == "Left" then -1 else 1)
		elseif key == "Up" or key == "Down" then
			local idx = if course then courseIndex else shortIndex
			local count = if course then #Catalog.courses else #Catalog.shorts
			action("choose", (idx + (if key == "Up" then -1 else 1) - 1) % count + 1)
		elseif course and key == "V" then
			action("practice", not practice)
		end
	elseif key == "Z" then
		action("signal", -1)
	elseif key == "X" then
		action("signal", 1)
	elseif key == "F" then
		action("signal", 0)
	elseif key == "H" then
		action("horn")
	elseif key == "Backspace" then
		startRestart(key)
	elseif key == "Q" or key == "E" then
		cancelRestart()
	elseif key == "P" then
		action("pause")
	elseif key == "B" or key == "Tab" then
		-- A first press must never discard the current drive. Require a
		-- release before a second press can leave the pause/result screen.
		if not keys.B and not keys.Tab then
			action(if mode == "Driving" or mode == "Replay" then "pause" else "menu")
		end
	elseif key == "T" then
		action("rewind")
	elseif key == "C" then
		action("view")
	elseif numbers[key] and numbers[key] <= 3 then
		action("view", numbers[key])
	elseif key == "M" then
		action("map")
	end
end
local function hold(key, on, input)
	if on then
		if not keys[key] then
			down(key)
		end
		keys[key] = true
		if input then
			held[input] = key
		end
	else
		keys[key] = nil
		cancelRestart(key)
	end
end
ui = UI.new(player, action, hold, touch)
local bindings = {}
for _, key in
	{
		"W",
		"S",
		"A",
		"D",
		"Up",
		"Down",
		"Left",
		"Right",
		"Space",
		"Q",
		"E",
		"Z",
		"X",
		"F",
		"C",
		"T",
		"Backspace",
		"H",
		"M",
		"N",
		"V",
		"P",
		"Tab",
		"B",
		"Return",
		"KeypadEnter",
		"One",
		"Two",
		"Three",
		"Four",
		"Five",
		"Six",
	}
do
	table.insert(bindings, Enum.KeyCode[key])
end
Actions:BindActionAtPriority("DriveInputs", function(_, state, input)
	local key = input.KeyCode.Name
	if Gui.MenuIsOpen or Input:GetFocusedTextBox() then
		hold(key, false)
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin then
		hold(key, true)
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		hold(key, false)
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.ContextActionPriority.High.Value + 30, table.unpack(bindings))
Input.InputEnded:Connect(function(input)
	cancelRestart(if input.UserInputType == Enum.UserInputType.MouseButton1 then "Mouse" else input)
	if held[input] then
		keys[held[input]] = nil
		held[input] = nil
	end
end)
Input.TouchMoved:Connect(function(input)
	if restart.source == input then
		local button = ui.restartButton
		local point = Vector2.new(input.Position.X, input.Position.Y) - button.AbsolutePosition
		if
			point.X < 0
			or point.Y < 0
			or point.X > button.AbsoluteSize.X
			or point.Y > button.AbsoluteSize.Y
		then
			cancelRestart(input)
		end
	end
end)
local function pause()
	clear()
	if mode == "Driving" then
		action("pause")
	end
end
Input.WindowFocusReleased:Connect(pause)
Input.TextBoxFocused:Connect(pause)
Gui.MenuOpened:Connect(pause)
local function controls()
	return {
		gas = keys.W or keys.Up,
		stop = keys.S or keys.Down,
		hard = keys.Space,
		turn = (if keys.D or keys.Right then 1 else 0) - (if keys.A or keys.Left then 1 else 0),
		look = (if keys.E then 1 else 0) - (if keys.Q then 1 else 0),
	}
end

local STEP = 1 / 60
local function draw(dt)
	if not g then
		return
	end
	if mode == "Loading" then
		return
	end
	if mode == "Menu" then
		view:draw(g, camera, true)
		return
	end
	if mode == "Driving" then
		accum += math.min(dt, 0.18)
		local input = controls()
		while accum >= STEP do
			g:step(input, STEP)
			accum -= STEP
			if g.result then
				status("Result")
				ui:modal(g, "result")
				break
			end
		end
		audio:update(g, mode == "Driving", dt, ui.voiceEnabled)
	elseif mode == "Replay" then
		playTime += math.min(dt, 0.1) * 0.8
		for _, f in g.frames do
			if f.t > playTime then
				break
			end
			record = f
		end
		if playTime > g.t + 0.85 then
			action("pause")
		end
	end
	if restart.source then
		local fraction = restart:progress(os.clock())
		if fraction >= 1 then
			begin()
			return
		end
		ui:restartProgress(fraction)
	end
	local frame = if mode == "Replay" then record else g
	frame.practice = g.practice
	view:draw(frame, camera, false)
	ui:draw(frame, g.d, camera, mode == "Replay", view.own)
end
Run:BindToRenderStep("DriveFrame", Enum.RenderPriority.Camera.Value + 1, draw)
showMenu()
