extends SceneTree
func _initialize():
	if "--stage3" not in OS.get_cmdline_user_args(): quit(2)
	else: call_deferred("go")
func go():
	var path := "res://krucze_ref_03/zasoby.json"
	if not FileAccess.file_exists(path): path="res://Krucze_Etap3/krucze_ref_03/zasoby.json"
	var model=JSON.parse_string(FileAccess.get_file_as_string(path)).models
	var f=FileAccess.open("res://maps/krucze/raport/etap3/inventory.tsv",FileAccess.WRITE)
	f.store_line("id\tsource\tobject\tparent\ttriangles\tminXYZ\tsizeXYZ\tmaterial; alpha mode; albedo dimensions; alpha detection")
	for i in model.size():
		if i in [1,2,3,4,5,22]: continue
		var m=model[i]
		var packed=load(m.path)
		if not packed:
			printerr("missing ",i)
			continue
		var scene=packed.instantiate()
		root.add_child(scene)
		var total=0
		var count=0
		var cache={}
		for n in scene.find_children("*","MeshInstance3D",true,false):
			if n.mesh==null:continue
			var aabb=n.global_transform*n.mesh.get_aabb()
			for k in n.mesh.get_surface_count():
				var ntri=maxi(n.mesh.surface_get_array_index_len(k),n.mesh.surface_get_array_len(k))/3
				var mat=n.get_active_material(k)
				var data="none"
				if mat is BaseMaterial3D:
					var tex=mat.albedo_texture
					if tex and not cache.has(tex): 
						var im=tex.get_image()
						if im.is_compressed():im.decompress()
						im.clear_mipmaps()
						im.resize(128,128)
						cache[tex]=im.detect_alpha()
					data=str(mat.resource_name,';',mat.transparency,';',tex.get_size() if tex else 0,';',cache.get(tex,-1))
				f.store_line("%d\t%s\t%s\t%s\t%d\t%s\t%s\t%s"%[i,m.path.get_file(),n.name,n.get_parent().name,ntri,aabb.position,aabb.size,data])
				total+=ntri
				count+=1
		print(i," ",m.path.get_file()," ",total," / ",count)
		scene.free()
		f.flush()
	f.close()
	quit()
