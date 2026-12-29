extends SceneTree
const W="res://maps/krucze/.build36/"
func _initialize():
	var field=load("res://maps/krucze/etap35/field.res")
	var names=field.get_meta("variants")
	var data={}
	FileAccess.open(W+"before",FileAccess.WRITE).store_buffer(field.get_meta("physics").to_byte_array())
	for i in names.size():
		var f=FileAccess.open(W+names[i]+".tri",FileAccess.WRITE)
		for tier in ["near","mid"]:
			var mesh=field.get_meta(tier)[i]
			if mesh:
				var v=mesh.get_faces()
				f.store_buffer(v.to_byte_array())
		f.close()
	print(names.size())
	quit()
