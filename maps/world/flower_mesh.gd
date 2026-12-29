extends RefCounted
## Side-visible flowers: a stem and a ring of upright petals, so they read
## from a walking camera, not only from above.


static func make(petal: Color, eye: Color, petals: int, head: float, stem_h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stem := Color(0.18, 0.42, 0.12)
	var half := 0.014
	_quad(st, Vector3(-half, 0, 0), Vector3(half, 0, 0), Vector3(half, stem_h, 0), Vector3(-half, stem_h, 0), stem)
	_quad(st, Vector3(0, 0, -half), Vector3(0, 0, half), Vector3(0, stem_h, half), Vector3(0, stem_h, -half), stem)
	var y := stem_h
	var width := head * 0.42
	for i in petals:
		var a := (float(i) + 0.5) / float(petals) * TAU
		var radial := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a)) * width
		var cup := 0.035
		var inner := radial * (head * 0.12) + Vector3(0, y + 0.01, 0)
		var outer := radial * head + Vector3(0, y + cup, 0)
		_quad(st, inner - side * 0.35, inner + side * 0.35, outer + side, outer - side, petal)
		# A second, slightly lower petal so the head has thickness from the side.
		var outer2 := radial * (head * 0.82) + Vector3(0, y - 0.01, 0)
		_quad(st, inner - side * 0.2, inner + side * 0.2, outer2 + side * 0.7, outer2 - side * 0.7, petal.darkened(0.08))
	for i in 10:
		var a0 := float(i) / 10.0 * TAU
		var a1 := float(i + 1) / 10.0 * TAU
		var r := head * 0.22
		_tri(st, Vector3(0, y + 0.04, 0), Vector3(cos(a0) * r, y + 0.02, sin(a0) * r), Vector3(cos(a1) * r, y + 0.02, sin(a1) * r), eye)
		_tri(st, Vector3(0, y + 0.02, 0), Vector3(cos(a0) * r, y + 0.05, sin(a0) * r), Vector3(cos(a1) * r, y + 0.05, sin(a1) * r), eye)
	st.generate_normals()
	return st.commit()


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	st.set_color(color)
	st.set_normal(Vector3.UP)
	st.add_vertex(a)
	st.set_color(color)
	st.add_vertex(b)
	st.set_color(color)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(st, a, b, c, color)
	_tri(st, a, c, d, color)
