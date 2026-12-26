-- Order is independent of the Godot save IDs. Only display labels live here.
local C = {}
C.courses = {
	{
		key = "Station",
		title = "금호어울림 정문  →  병점역",
		tag = "동탄중앙로 · 10용사로 · 떡전골로",
		photo = "동탄에서 병점역까지",
	},
	{
		key = "Home",
		title = "병점역  →  금호어울림 정문",
		tag = "떡전골로 · 10용사로 · 동탄공원로",
		photo = "병점역에서 동탄까지",
	},
}
C.shorts = {
	{
		key = "Alley",
		title = "골목 끝 우회전",
		tag = "가려진 교차로",
		tip = "골목 끝에서 양쪽을 살핀 뒤 우회전하세요.",
	},
	{
		key = "ThirdLane",
		title = "세 번째 차로",
		tag = "차로 변경",
		tip = "앞차와 간격을 두고 오른쪽을 확인한 뒤 3차로로 옮기세요.",
	},
	{
		key = "Ramp",
		title = "오르막 합류로",
		tag = "합류",
		tip = "오르막을 따라 양보선으로 접근하고 본선이 비었을 때 합류하세요.",
	},
	{
		key = "Night",
		title = "야간 직선도로",
		tag = "야간 주행",
		tip = "주차된 차 사이를 살피고 급제동할 때 F로 뒤차에 알리세요.",
	},
	{
		key = "School",
		title = "스쿨존 횡단보도",
		tag = "어린이 보호구역",
		tip = "횡단보도를 건너는 자전거가 모두 지나갔는지 확인하세요.",
	},
	{
		key = "Crossing",
		title = "비어 있는 우회전 차로",
		tag = "보행자 양보",
		tip = "정지선 앞에서 멈추고 횡단보도가 비었는지 확인한 뒤 우회전하세요.",
	},
}
function C.name(key)
	for _, list in { C.courses, C.shorts } do
		for _, i in list do
			if i.key == key then
				return i
			end
		end
	end
end
local cache = {}
function C.load(key)
	if cache[key] then
		return cache[key]
	end
	local folder = game:GetService("ReplicatedStorage"):WaitForChild("Routes"):WaitForChild(key)
	local pieces = {}
	for i = 1, folder:GetAttribute("Count") do
		local piece = folder:WaitForChild(tostring(i))
		pieces[i] = piece.Value
	end
	local d = game:GetService("HttpService"):JSONDecode(table.concat(pieces))
	cache[key] = d
	return d
end
return C
