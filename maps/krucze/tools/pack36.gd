extends SceneTree
## The resource includes all draw buffers and explicit dependencies for export.
const BASE := "res://maps/krucze/"
const W := BASE+".build36/"


func _initialize() -> void:
	if "--stage35" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var field := Resource.new()
	var variants: Array = JSON.parse_string(FileAccess.get_file_as_string(W+"variants.json"))
	var original:=load(BASE+"etap35/field.res")
	assert(PackedStringArray(variants)==original.get_meta("variants"))
	for key in ["variants","near","mid"]:
		field.set_meta(key,original.get_meta(key))
	field.set_meta("bounds",FileAccess.get_file_as_bytes(W+"bounds").to_float32_array())
	field.set_meta("groups",FileAccess.get_file_as_bytes(W+"groups").to_int32_array())
	field.set_meta("physics",FileAccess.get_file_as_bytes(W+"colliders").to_float32_array())
	field.set_meta("instances",FileAccess.get_file_as_bytes(W+"buffers").to_float32_array())
	field.set_meta("checks",JSON.parse_string(FileAccess.get_file_as_string(W+"scatter.json")).hashes)
	print(field.get_meta("groups").size()/7," groups / ",field.get_meta("instances").size()/16," transforms")
	quit(ResourceSaver.save(field,BASE+"etap36/field.res",ResourceSaver.FLAG_COMPRESS))


