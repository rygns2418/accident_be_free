extends RefCounted

const FILE := "user://driving.cfg"
var values := {
	"sensitivity":1.0,"fov":72.0,"height":0.0,"motion":.62,
	"volume":.68,"economy":OS.has_feature("web"),"auto_replay":false
}
var records := {}
var persist := true

func read() -> void:
	var file := ConfigFile.new()
	if not persist or file.load(FILE)!=OK: return
	apply_config(file)

func apply_config(file: ConfigFile) -> void:
	for key in values:
		var v = file.get_value("settings",key,values[key])
		if typeof(v)==typeof(values[key]): values[key]=v
	# Preserve archived scores when saving an older profile.
	for k in ["lesson","course","practice","sim","home","home_practice"]:
		var data = file.get_value("score",k,{})
		if data is Dictionary: records[k]=data

func save() -> void:
	if not persist: return
	var file := ConfigFile.new()
	for key in values: file.set_value("settings",key,values[key])
	for key in records: file.set_value("score",key,records[key])
	var error := file.save(FILE)
	if error!=OK: push_warning("주행 설정 저장 실패 " + error_string(error))

func category(stage: int, practice:=false) -> String:
	# The retired test circuit used slot 6 in the old course table.
	if stage==preload("res://scripts/home_route.gd").HOME_INDEX: return "home_practice" if practice else "home"
	if preload("res://scripts/course_catalog.gd").DIRECTIONS.has(stage): return "practice" if practice else "course"
	return "lesson"

func best(stage: int, practice:=false) -> int:
	return records.get(category(stage,practice),{}).get(stage,-1)

func complete(stage: int, points: int, practice:=false) -> void:
	var key := category(stage,practice)
	if not records.has(key): records[key]={}
	records[key][stage]=maxi(points,best(stage,practice))
	save()
