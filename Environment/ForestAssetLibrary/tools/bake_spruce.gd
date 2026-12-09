extends SceneTree
## Combine Sketchfab spruce GLBs into one Mesh (multi-surface) with origin at the trunk base.

const SRC := {
	"spruce_maxwell_sapling": "res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/source/spruce_maxwell_sapling.glb",
	"spruce_6m_juvenile": "res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/source/spruce_6m_juvenile.glb",
	"spruce_7m_forest": "res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/source/spruce_7m_forest.glb",
	"spruce_14m_damaged": "res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/source/spruce_14m_damaged.glb",
	"spruce_27m_old": "res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/source/spruce_27m_old.glb",
}
const OUT := "res://Environment/ForestAssetLibrary/Trees/NorwaySpruce/Instancer/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for key in SRC.keys():
		_bake_one(key, SRC[key])
	print("SPRUCE_BAKE_DONE")
	quit()


func _bake_one(key: String, src: String) -> void:
	if not ResourceLoader.exists(src):
		print("MISSING ", src)
		return
	var packed: PackedScene = load(src)
	if packed == null:
		print("LOAD_FAIL ", src)
		return
	var scene_root: Node = packed.instantiate()
	get_root().add_child(scene_root)
	var meshes := _find_meshes(scene_root)
	print("SPRUCE ", key, " parts=", meshes.size())
	var combined := _combine(meshes)
	scene_root.free()
	if combined == null:
		print("COMBINE_FAIL ", key)
		return
	var mesh_path := OUT + key + ".res"
	ResourceSaver.save(combined["mesh"], mesh_path)
	var inst := MeshInstance3D.new()
	inst.name = key + "LOD0"
	inst.mesh = combined["mesh"]
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var holder := Node3D.new()
	holder.name = key
	holder.add_child(inst)
	inst.owner = holder
	var scene := PackedScene.new()
	scene.pack(holder)
	ResourceSaver.save(scene, OUT + key + ".tscn")
	holder.free()
	print("  height=", combined["height"], " radius=", combined["radius"], " surfaces=", combined["surfaces"], " -> ", OUT + key + ".tscn")


func _find_meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		out.append(node)
	for child in node.get_children():
		out.append_array(_find_meshes(child))
	return out


func _combine(meshes: Array[MeshInstance3D]) -> Dictionary:
	if meshes.is_empty():
		return {}
	var surfaces: Array = []
	var materials: Array = []
	var min_y := INF
	var max_y := -INF
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	var sample: Array[Vector3] = []
	for mi in meshes:
		var src: Mesh = mi.mesh
		var xform: Transform3D = mi.global_transform
		for s in src.get_surface_count():
			var arr: Array = src.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if verts.is_empty():
				continue
			sample.append(xform * verts[0])
			sample.append(xform * verts[verts.size() / 2])
			sample.append(xform * verts[verts.size() - 1])
	var z_up := _looks_z_up(sample)
	print("  z_up=", z_up)
	for mi in meshes:
		var src: Mesh = mi.mesh
		var xform: Transform3D = mi.global_transform
		var basis := xform.basis.orthonormalized()
		for s in src.get_surface_count():
			var arr: Array = src.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for i in verts.size():
				var p: Vector3 = xform * verts[i]
				if z_up:
					p = Vector3(p.x, p.z, -p.y)
				verts[i] = p
				min_y = minf(min_y, p.y)
				max_y = maxf(max_y, p.y)
				min_x = minf(min_x, p.x)
				max_x = maxf(max_x, p.x)
				min_z = minf(min_z, p.z)
				max_z = maxf(max_z, p.z)
				if nrm.size() == verts.size():
					var n: Vector3 = basis * nrm[i]
					if z_up:
						n = Vector3(n.x, n.z, -n.y)
					nrm[i] = n.normalized()
			arr[Mesh.ARRAY_VERTEX] = verts
			if nrm.size() == verts.size():
				arr[Mesh.ARRAY_NORMAL] = nrm
			surfaces.append(arr)
			var mat := src.surface_get_material(s)
			if mat == null:
				mat = mi.get_surface_override_material(s)
			if mat == null and mi.material_override:
				mat = mi.material_override
			materials.append(mat)
	if surfaces.is_empty() or min_y == INF:
		return {}
	var origin := Vector3((min_x + max_x) * 0.5, min_y, (min_z + max_z) * 0.5)
	var out := ArrayMesh.new()
	for s in surfaces.size():
		var arr: Array = surfaces[s]
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			verts[i] -= origin
		arr[Mesh.ARRAY_VERTEX] = verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if materials[s]:
			out.surface_set_material(s, materials[s])
	var radius := maxf(max_x - min_x, max_z - min_z) * 0.5
	return {"mesh": out, "height": max_y - min_y, "radius": radius, "surfaces": surfaces.size()}


func _looks_z_up(sample: Array[Vector3]) -> bool:
	if sample.is_empty():
		return false
	var min_p := sample[0]
	var max_p := sample[0]
	for p in sample:
		min_p.x = minf(min_p.x, p.x)
		min_p.y = minf(min_p.y, p.y)
		min_p.z = minf(min_p.z, p.z)
		max_p.x = maxf(max_p.x, p.x)
		max_p.y = maxf(max_p.y, p.y)
		max_p.z = maxf(max_p.z, p.z)
	var size := max_p - min_p
	return size.y < maxf(size.x, size.z) * 0.85
