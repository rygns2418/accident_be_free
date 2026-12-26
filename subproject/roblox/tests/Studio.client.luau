-- Appended only to a disposable build to drive the same callbacks as the UI.
task.spawn(function()
	local function waitFor(nextState)
		local deadline = os.clock() + 14
		repeat
			task.wait(0.08)
		until mode == nextState or os.clock() > deadline
		assert(mode == nextState, "wanted " .. nextState .. ", got " .. mode)
	end
	local function checkNavigation(key)
		local nav = ui.navigator
		assert(ui.drive.Visible and nav.map.Visible and nav.map.AbsoluteSize.Y > 0, "missing local map")
		assert(nav.path.lines[1] and nav.path.lines[1].Visible, "no path drawn for " .. key)
		assert(nav.distance.TextFits and nav.action.TextFits and nav.place.TextFits, "clipped route cue")
		assert(
			nav.action.TextBounds.X + nav.place.TextBounds.X < nav.action.AbsoluteSize.X,
			"overlapping route cue: " .. nav.action.Text .. " / " .. nav.place.Text
		)
	end
	local function fullRun()
		local store = game:GetService("ReplicatedStorage")
		if not store:FindFirstChild("CourseChecks") then
			return
		end
		local courseChecks = require(store.CourseChecks)
		local shortChecks = require(store.ShortChecks)
		-- From here on, supply fixed-step test inputs instead of the keyboard.
		-- Draw one frame per 0.4 s while moving the real streaming focus.
		Run:UnbindFromRenderStep("DriveFrame")
		local V = Vector3.new
		for _, key in { "Station", "Home", "Alley", "ThirdLane", "Ramp", "Night", "School", "Crossing" } do
			print("PORT_START", key)
			local d = Catalog.load(key)
			local course = d.length ~= nil
			local g = Session.new(d, course, 0, 1)
			view:reset(d)
			assert(view:load(g.p), "missing start for " .. key)
			ui:onRoad(d, course)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { view.root }
			local misses, checks, retries, high, largest = 0, 0, 0, 0, 0
			local function probe(state, step)
				if step % 24 ~= 0 and not state.result then
					return
				end
				local p = state.p
				if step % 96 == 0 then
					view:focus(p)
				end
				view:draw(state, 1, false)
				ui:draw(state, d, 1, false)
				task.wait()
				if not state.result then
					checkNavigation(key)
				end
				local at = V(d.origin[1] + p.x, p.y, d.origin[2] + p.z) * d.scale
				local function ground()
					return workspace:Raycast(at + V(0, 1.3, 0), V(0, -7, 0), params)
				end
				local hit = ground()
				if not hit then
					retries += 1
					view:load(p)
					task.wait(0.05)
					hit = ground()
				end
				checks += 1
				if not hit then
					misses += 1
					if misses <= 4 then
						print("PORT_NO_GROUND", key, p.s, p.x, p.z)
					end
				else
					local dy = math.abs(at.Y - hit.Position.Y) / d.scale
					largest = math.max(largest, dy)
					if dy > 0.25 then
						high += 1
						if high <= 3 then
							print("PORT_HEIGHT", key, p.s, p.x, p.z, dy, hit.Instance.Name)
						end
					end
				end
				if step % 12000 == 0 then
					print("PORT_DISTANCE", key, p.s, checks)
				end
			end
			if course then
				courseChecks(key, true, 1, g, probe)
			else
				assert(shortChecks(d, nil, g, probe))
			end
			print(
				"PORT_FINISH",
				key,
				g.result.ok,
				math.round(g.p.distance),
				g.contacts,
				g.events,
				checks,
				retries,
				misses,
				high,
				largest
			)
			assert(misses == 0, key .. " road surface missing")
			assert(high == 0, key .. " road surface height mismatch")
			task.wait(0.3)
		end
	end
	local function report()
		waitFor("Menu")
		print("PORT_MENU", mode, current, ui.gui.AbsoluteSize, #view.root:GetDescendants())
		assert(ui.menu.Visible and not ui.drive.Visible)
		for _, id in { "Station", "Home", "Alley", "ThirdLane", "Ramp", "Night", "School", "Crossing" } do
			local d = Catalog.load(id)
			assert(#d.walls > 20, "walls missing")
			if d.length then
				assert(#d.points > 4400 and #d.fleet > 40)
			end
		end
		action("play")
		waitFor("Driving")
		checkNavigation("Station")
		assert(not ui.map.Visible and ui.navigator.action.Text == "좌회전")
		local startGap = ui.navigator.route.distance
		local legend = ui.drive:FindFirstChild("DrivingKeys", true)
		assert(
			legend
				and legend.TextFits
				and legend.Text:find("↑ 가속")
				and legend.Text:find("↓ 제동")
				and legend.Text:find("← → 조향"),
			"missing or clipped driving keys"
		)
		hold("Left", true)
		assert(controls().turn == -1)
		hold("Left", false)
		hold("Right", true)
		assert(controls().turn == 1)
		hold("Right", false)
		assert(controls().turn == 0)
		hold("Up", true)
		task.wait(0.55)
		hold("Up", false)
		print("PORT_MOVE", mode, g.p.s, g.p.speed, g.p.z, #view.scene:GetDescendants())
		assert(g.p.speed > 0 and ui.drive.Visible and g.p.z < 19)
		assert(ui.navigator.route.distance < startGap)
		print("PORT_AUDIO", audio.wind.Volume, audio.motor.Volume, audio.relay.Volume)
		assert(audio.wind.Volume > 0.04 and audio.motor.Volume > 1 and audio.relay.Volume > 0.5)
		down("M")
		down("X")
		task.wait(0.25)
		assert(
			ui.map.Visible
				and ui.mirror.box.Visible
				and ui.map.AbsolutePosition.X + ui.map.AbsoluteSize.X < ui.mirror.box.AbsolutePosition.X,
			"route covers right mirror"
		)
		down("Z")
		task.wait(0.25)
		assert(
			ui.mirror.box.AbsolutePosition.X + ui.mirror.box.AbsoluteSize.X < ui.map.AbsolutePosition.X,
			"route covers left mirror"
		)
		down("Z")
		down("M")
		hold("Down", true)
		task.wait(1.9)
		hold("Down", false)
		assert(
			g.p.speed < 0 and ui.mirror.box.Visible and ui.mirror.side == 0,
			"cannot back up with rear view"
		)
		print("PORT_REVERSE", g.p.speed, ui.mirror.text.Text)
		action("pause")
		waitFor("Paused")
		assert(not audio.wind.IsPlaying and not audio.motor.IsPlaying)
		action("pause")
		waitFor("Driving")
		action("menu")
		waitFor("Menu")
		action("choose", 2)
		waitFor("Menu")
		action("practice", true)
		action("play")
		waitFor("Driving")
		print("PORT_HOME", mode, g.d.key, g.practice, #view.root:GetDescendants())
		assert(g.practice and g.d.key == "Home" and not g.result)
		checkNavigation("Home")
		assert(ui.navigator.action.Text == "우회전")
		action("menu")
		waitFor("Menu")
		action("tab", 2)
		waitFor("Menu")
		for k = 1, 6 do
			if k > 1 then
				action("choose", k)
				waitFor("Menu")
			end
			action("play")
			waitFor("Driving")
			task.wait(0.2)
			print(
				"PORT_LESSON",
				k,
				current,
				math.floor(g.p.speed * 3.6 + 0.5),
				mode,
				#view.root:GetDescendants()
			)
			assert(g.d.key == Catalog.shorts[k].key and mode == "Driving")
			checkNavigation(current)
			if k == 2 then
				repeat
					task.wait(0.05)
				until g.p.z < 87 or mode ~= "Driving"
				hold("E", true)
				task.wait(0.75)
				hold("E", false)
				assert(g.state.braked and ui.mirror.box.Visible, "head check did not reveal traffic")
				assert(ui.street.Text:find("↓ 제동"), "missing brake hint after right check")
				local mirrored = 0
				for source, copy in ui.mirror.near do
					local delta = source.Position - ui.mirror.origin
					assert((copy.Position - Vector3.new(-delta.X, delta.Y, delta.Z)).Magnitude < 0.01)
					if source.Parent and source.Parent.Name == "Road" then
						mirrored += 1
					end
				end
				assert(mirrored >= 3, "no reflected road")
				print("PORT_MIRROR", mirrored)
				waitFor("Result")
				action("replay")
				waitFor("Replay")
				task.wait(0.16)
				action("pause")
				action("rewind")
				waitFor("Driving")
				assert(not g.state.braked)
			end
			action("view", 2)
			task.wait(0.12)
			action("view", 3)
			task.wait(0.12)
			action("view", 1)
			action("menu")
			waitFor("Menu")
		end
		fullRun()
	end
	local ok, err = xpcall(report, debug.traceback)
	print("PORT_TEST_FINISH", ok, err or "passed")
	game.ReplicatedStorage.PortReport:FireServer(ok, err or "all maps played")
end)
