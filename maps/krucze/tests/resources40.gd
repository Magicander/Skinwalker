extends SceneTree
var seen:Dictionary
var songs:=[]
var failures:=0
func scan(path:String):
	if seen.has(path):return
	seen[path]=true
	if not ResourceLoader.exists(path) or ".build" in path or "Krucze_Etap" in path or "krucze_ref" in path:
		failures+=1
		printerr("Unexpected dependency ",path)
		return
	if path.ends_with(".mp3"):songs.append(path)
	for d in ResourceLoader.get_dependencies(path):
		var parts=d.split("::")
		var dep=parts[0]
		if dep.begins_with("uid://"):
			var id=ResourceUID.text_to_id(dep)
			dep=ResourceUID.get_id_path(id) if ResourceUID.has_id(id) else parts[-1]
		scan(dep)
func _initialize():
	scan("res://maps/krucze/jezioro_krucze.tscn")
	if songs.size()!=3 or "res://audio/forest_ambience.mp3" in songs:failures+=1
	print(seen.size()," references, ",songs.size()," tracks, ",failures," failures")
	quit(int(failures!=0))
