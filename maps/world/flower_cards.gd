extends RefCounted
## Pulls the wildflower cards out of the grass GLB.
## The atlas keeps flowers on the right half; the forest grass shader paints them green,
## so the meadow uses these cards with their own colours.


static func meshes(glb_path: String) -> Array[ArrayMesh]:
	var out: Array[ArrayMesh] = []
	if not ResourceLoader.exists(glb_path):
		return out
	var packed: PackedScene = load(glb_path)
	var src: Node3D = packed.instantiate()
	var mi: MeshInstance3D = src.find_child("Grass_Reeds_LOD0_GrassBase_0", true, false)
	if mi == null or mi.mesh == null:
		src.free()
		return out
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var xf: Transform3D = src.transform
	var _walk := src
	# The imported scene may nest the mesh; bake the mesh node transform.
	xf = mi.transform
	var parent := mi.get_parent()
	while parent and parent != src:
		xf = parent.transform * xf
		parent = parent.get_parent()

	var islands := _islands(verts, uvs, idx, xf)
	var clusters := _cluster(islands)
	var seen := {}
	var basis := xf.basis
	for cluster in clusters:
		var key := _uv_key(cluster.uv)
		if seen.has(key):
			continue
		seen[key] = true
		var mesh := _mesh_from(cluster, verts, norms, uvs, idx, xf, basis)
		if mesh:
			mesh.surface_set_material(0, mi.mesh.surface_get_material(0))
			out.append(mesh)
	src.free()
	return out


static func _islands(verts: PackedVector3Array, uvs: PackedVector2Array, idx: PackedInt32Array, xf: Transform3D) -> Array:
	var parent := {}
	var i := 0
	while i + 2 < idx.size():
		if _flower_tri(uvs, idx, i):
			_union(parent, idx[i], idx[i + 1])
			_union(parent, idx[i + 1], idx[i + 2])
		i += 3
	var groups := {}
	i = 0
	while i + 2 < idx.size():
		if _flower_tri(uvs, idx, i):
			var root := _find(parent, idx[i])
			if not groups.has(root):
				groups[root] = []
			groups[root].append(i)
		i += 3
	var islands: Array = []
	for root in groups:
		var box := AABB()
		var any := false
		var uv := Vector2.ZERO
		for t in groups[root]:
			for k in 3:
				var vi: int = idx[t + k]
				var p: Vector3 = xf * verts[vi]
				box = AABB(p, Vector3.ZERO) if not any else box.expand(p)
				any = true
				uv += uvs[vi]
		uv /= float(groups[root].size() * 3)
		islands.append({"tris": groups[root], "box": box, "center": box.get_center(), "uv": uv})
	return islands


static func _cluster(islands: Array) -> Array:
	var used := {}
	var clusters: Array = []
	for i in islands.size():
		if used.has(i):
			continue
		var tris: Array = []
		tris.append_array(islands[i].tris)
		var uv: Vector2 = islands[i].uv
		var box: AABB = islands[i].box
		used[i] = true
		for j in range(i + 1, islands.size()):
			if used.has(j):
				continue
			if islands[i].center.distance_to(islands[j].center) > 0.42:
				continue
			used[j] = true
			tris.append_array(islands[j].tris)
			box = box.merge(islands[j].box)
			uv = (uv + islands[j].uv) * 0.5
		clusters.append({"tris": tris, "box": box, "uv": uv})
	return clusters


static func _mesh_from(cluster: Dictionary, verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, idx: PackedInt32Array, xf: Transform3D, basis: Basis) -> ArrayMesh:
	var box: AABB = cluster.box
	if box.size.y < 0.12:
		return null
	var origin := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in cluster.tris:
		for k in 3:
			var vi: int = idx[t + k]
			st.set_uv(uvs[vi])
			if norms.size() == verts.size():
				st.set_normal((basis * norms[vi]).normalized())
			st.add_vertex(xf * verts[vi] - origin)
	st.generate_normals()
	return st.commit()


static func _flower_tri(uvs: PackedVector2Array, idx: PackedInt32Array, i: int) -> bool:
	var uv := (uvs[idx[i]] + uvs[idx[i + 1]] + uvs[idx[i + 2]]) / 3.0
	return uv.x >= 0.5


static func _uv_key(uv: Vector2) -> String:
	return "%d_%d" % [int(uv.x * 40.0), int(uv.y * 40.0)]


static func _find(parent: Dictionary, x: int) -> int:
	if not parent.has(x):
		parent[x] = x
	var p: int = parent[x]
	if p != x:
		parent[x] = _find(parent, p)
	return parent[x]


static func _union(parent: Dictionary, a: int, b: int) -> void:
	var ra := _find(parent, a)
	var rb := _find(parent, b)
	if ra != rb:
		parent[rb] = ra
