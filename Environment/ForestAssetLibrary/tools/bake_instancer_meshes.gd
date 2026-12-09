extends SceneTree
## Headless baker: one MeshInstance3D per file, transforms applied, origin at the base.

const OUT_DIR := "res://Environment/ForestAssetLibrary/Terrain3D/InstancerMeshes/"

const SOURCES := [
	"res://Environment/ForestAssetLibrary/Vegetation/Ferns/fern_02/fern_02_1k.gltf",
	"res://Environment/ForestAssetLibrary/Vegetation/Bushes/shrub_02/shrub_02_1k.gltf",
	"res://Environment/ForestAssetLibrary/Vegetation/Bushes/shrub_03/shrub_03_1k.gltf",
	"res://Environment/ForestAssetLibrary/Vegetation/Moss/moss_01/moss_01_1k.gltf",
	"res://Environment/ForestAssetLibrary/Rocks/Small/rock_07/rock_07_1k.gltf",
	"res://Environment/ForestAssetLibrary/Rocks/Small/rock_09/rock_09_1k.gltf",
	"res://Environment/ForestAssetLibrary/Rocks/Medium/rock_moss_set_01/rock_moss_set_01_1k.gltf",
	"res://Environment/ForestAssetLibrary/Rocks/Large/rock_moss_set_02/rock_moss_set_02_1k.gltf",
	"res://Environment/ForestAssetLibrary/Debris/Logs/tree_stump_01/tree_stump_01_1k.gltf",
	"res://Environment/ForestAssetLibrary/Debris/Logs/tree_stump_02/tree_stump_02_1k.gltf",
	"res://Environment/ForestAssetLibrary/Debris/Branches/dry_branches_medium_01/dry_branches_medium_01_1k.gltf",
	"res://Environment/ForestAssetLibrary/Trees/FallenTrees/dead_tree_trunk/dead_tree_trunk_1k.gltf",
]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var report: Array = []
	for src in SOURCES:
		if not ResourceLoader.exists(src):
			print("MISSING ", src)
			continue
		var packed: PackedScene = load(src)
		if packed == null:
			push_warning("Failed to load %s" % src)
			continue
		var scene_root: Node = packed.instantiate()
		get_root().add_child(scene_root)
		var meshes := _find_meshes(scene_root)
		print("BAKE ", src, " meshes=", meshes.size())
		for mi in meshes:
			var path := _export_mesh(mi)
			if path != "":
				report.append(path)
		scene_root.free()
	var f := FileAccess.open(OUT_DIR + "baked_index.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "\t"))
	f.close()
	print("BAKE_DONE ", report.size())
	quit()


func _find_meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		out.append(node)
	for child in node.get_children():
		out.append_array(_find_meshes(child))
	return out


func _export_mesh(mi: MeshInstance3D) -> String:
	var baked := _bake_array_mesh(mi)
	if baked == null:
		return ""
	var safe := mi.name.validate_filename()
	var mesh_path := OUT_DIR + safe + ".res"
	var err := ResourceSaver.save(baked, mesh_path)
	if err != OK:
		push_error("save mesh failed %s %s" % [mesh_path, err])
		return ""
	var inst := MeshInstance3D.new()
	inst.name = safe + "LOD0"
	inst.mesh = baked
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var holder := Node3D.new()
	holder.name = safe
	holder.add_child(inst)
	inst.owner = holder
	var scene := PackedScene.new()
	scene.pack(holder)
	var scene_path := OUT_DIR + safe + ".tscn"
	err = ResourceSaver.save(scene, scene_path)
	holder.free()
	print("  wrote ", scene_path)
	return scene_path


func _bake_array_mesh(mi: MeshInstance3D) -> ArrayMesh:
	var src: Mesh = mi.mesh
	var xform: Transform3D = mi.global_transform
	var surfaces: Array = []
	var materials: Array = []
	var min_y := INF
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for s in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var basis := xform.basis.orthonormalized()
		for i in verts.size():
			var p: Vector3 = xform * verts[i]
			verts[i] = p
			min_y = minf(min_y, p.y)
			min_x = minf(min_x, p.x)
			max_x = maxf(max_x, p.x)
			min_z = minf(min_z, p.z)
			max_z = maxf(max_z, p.z)
			if nrm.size() == verts.size():
				nrm[i] = (basis * nrm[i]).normalized()
		arr[Mesh.ARRAY_VERTEX] = verts
		if nrm.size() == verts.size():
			arr[Mesh.ARRAY_NORMAL] = nrm
		surfaces.append(arr)
		var mat := src.surface_get_material(s)
		if mat == null and mi.get_surface_override_material(s):
			mat = mi.get_surface_override_material(s)
		materials.append(mat)
	if surfaces.is_empty() or min_y == INF:
		return null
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
	return out
