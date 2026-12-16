extends RefCounted

const FILE := "user://driving.cfg"
var values := {
	"training":false,"sensitivity":1.0,"fov":72.0,"height":0.0,"motion":.62,
	"volume":.68,"economy":OS.has_feature("web"),"assist":false,"auto_replay":false
}
var records := {}
var persist := true

func read() -> void:
	var file := ConfigFile.new()
	if not persist or file.load(FILE)!=OK: return
	for key in values:
		var v = file.get_value("settings",key,values[key])
		if typeof(v)==typeof(values[key]): values[key]=v
	for k in ["sim","lesson"]:
		var data = file.get_value("score",k,{})
		if data is Dictionary: records[k]=data

func save() -> void:
	if not persist: return
	var file := ConfigFile.new()
	for key in values: file.set_value("settings",key,values[key])
	for key in records: file.set_value("score",key,records[key])
	var error := file.save(FILE)
	if error!=OK: push_warning("주행 설정 저장 실패 " + error_string(error))

func best(stage: int) -> int:
	return records.get("lesson" if values.training else "sim",{}).get(stage,-1)

func complete(stage: int, points: int) -> void:
	var key := "lesson" if values.training else "sim"
	if not records.has(key): records[key]={}
	records[key][stage]=maxi(points,best(stage))
	save()
