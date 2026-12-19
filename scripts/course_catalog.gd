extends RefCounted

# Keep the saved stage IDs independent of the catalogue order. Each entry
# groups its own directions, even if they use different roads and scenes.
const Station = preload("res://scripts/dongtan_route.gd")
const Home = preload("res://scripts/home_route.gd")
const COURSES := [
	{
		"title": Station.NAME+" ↔ 병점역",
		"area": "경기 화성시",
		"stages": [Station.INDEX,Home.HOME_INDEX],
	},
]
const DIRECTIONS := {
	Station.INDEX: {
		"world": preload("res://scripts/dongtan.gd"),
		"label": "금호어울림 → 병점역",
		"via": "동탄중앙로    /    10용사로    /    떡전골로",
		"brief": "정문에서 좌회전해 병점역 주차장까지 주행하세요.",
	},
	Home.HOME_INDEX: {
		"world": preload("res://scripts/home_course.gd"),
		"label": "병점역 → 금호어울림",
		"via": "떡전골로  /  10용사로  /  동탄공원로  /  동탄지성로",
		"brief": "역 주차장에서 우회전해 금호어울림 정문 안에 정차하세요.",
	},
}

static func course_for(stage: int) -> int:
	for i in COURSES.size():
		if stage in COURSES[i].stages: return i
	return -1

static func adjacent_stage(stage: int,step: int) -> int:
	if COURSES.size()==1: return stage
	var next:=posmod(course_for(stage)+step,COURSES.size())
	return COURSES[next].stages[0]

static func directions(stage: int) -> Array:
	var i:=course_for(stage)
	return COURSES[i].stages if i>=0 else []
