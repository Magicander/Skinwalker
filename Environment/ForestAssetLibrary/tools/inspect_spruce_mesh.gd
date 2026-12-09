extends SceneTree

func _initialize() -> void:
	var paths := [
		"res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/Instancer/spruce_6m_juvenile.res",
		"res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/source/spruce_6m_juvenile.glb",
	]
	for p in paths:
		print("PATH ", p, " exists=", ResourceLoader.exists(p))
		var res = load(p)
		print("  loaded ", res)
		if res is Mesh:
			var m: Mesh = res
			print("  surfaces ", m.get_surface_count(), " aabb ", m.get_aabb())
			for s in m.get_surface_count():
				print("   surf", s, " mat ", m.surface_get_material(s), " arrays ", m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size())
		if res is PackedScene:
			var n: Node = res.instantiate()
			print("  packed root ", n, " children ", n.get_child_count())
			_dump(n, "  ")
			n.free()
	quit()


func _dump(n: Node, pad: String) -> void:
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		print(pad, n.name, " MI mesh=", mi.mesh, " xform=", mi.global_transform.origin if n.is_inside_tree() else mi.position)
		if mi.mesh:
			print(pad, "  aabb ", mi.mesh.get_aabb(), " surfs ", mi.mesh.get_surface_count())
	for c in n.get_children():
		_dump(c, pad + "  ")
