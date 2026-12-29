extends SceneTree
## Audit serialized dependencies in the installed, exportable forest.
var checked := {}
var failures := 0
const BASE := "res://maps/krucze/"


func _initialize() -> void:
	_scan(BASE+"etap34/weather.gd")
	_scan(BASE+"etap31/deck_player.gd")
	_scan(BASE+"etap31/overcast.gdshader")
	_scan(BASE+"etap37/forest.tscn")
	_scan(BASE+"etap37/ground.tres")
	_scan(BASE+"etap35/camp.gd")
	_scan(BASE+"etap35/meshes/picnic_near.res")
	for i in 6: _scan(BASE+"etap35/meshes/moss35"+str(i)+"_near.res")
	_scan(BASE+"etap31/ground/assets.tres")
	_scan(BASE+"etap31/P2.tscn")
	_scan(BASE+"etap31/P5.tscn")
	if not checked.has(BASE+"etap37/field.res") or checked.size()<350:
		push_error("Missing mesh library")
		failures+=1
	print(checked.size()," reachable resources, forbidden references ",failures)
	quit(1 if failures>0 else 0)


func _scan(file: String) -> void:
	if checked.has(file): return
	checked[file]=true
	if file.contains(".checks/") or file.contains(".build31/") or file.contains(".build34/") or file.contains(".build35/") or file.contains(".build37/") or file.contains(".build36/") or file.contains("krucze_ref") or file.contains("/tools/") or file.get_extension().to_lower() in ["glb","gltf","blend","csv","json","u8"] or not ResourceLoader.exists(file):
		push_error(file)
		failures+=1
		return
	for dep in ResourceLoader.get_dependencies(file):
		var parts := dep.split("::")
		var path := parts[0]
		if path.begins_with("uid://"):
			var uid := ResourceUID.text_to_id(path)
			path=ResourceUID.get_id_path(uid) if ResourceUID.has_id(uid) else parts[-1]
		_scan(path)
