-- Only included by the local test build. Never present in the shipped place.
local service = game:GetService("StudioTestService")
local done = false
game.ReplicatedStorage.PortReport.OnServerEvent:Connect(function(_, ok, message)
	if done then
		return
	end
	print("PORT_REPORT", ok, message)
	done = true
	service:EndTest(ok)
end)
task.delay(if game.ReplicatedStorage:FindFirstChild("CourseChecks") then 360 else 105, function()
	if not done then
		print("PORT_TIMEOUT")
		service:EndTest(false)
	end
end)
