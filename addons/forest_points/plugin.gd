@tool
extends EditorPlugin

var _dock: VBoxContainer
var _place_toggle: CheckButton
var _dialog: ConfirmationDialog
var _name_edit: LineEdit
var _pending := Vector3.INF
var _placing := false


func _enter_tree() -> void:
	_dock = VBoxContainer.new()
	_dock.name = "Punkty lasu"
	var hint := Label.new()
	hint.text = "Włącz stawianie, kliknij mapę i od razu wpisz nazwę."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dock.add_child(hint)
	_place_toggle = CheckButton.new()
	_place_toggle.text = "Stawiaj punkty kliknięciem"
	_place_toggle.toggled.connect(_on_place_toggled)
	_dock.add_child(_place_toggle)
	# Bottom tab is always visible; the right dock was easy to miss next to Terrain3D.
	add_control_to_bottom_panel(_dock, "Punkty lasu")
	set_input_event_forwarding_always_enabled()

	_dialog = ConfirmationDialog.new()
	_dialog.title = "Nazwa punktu"
	_dialog.ok_button_text = "Zapisz"
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(280, 0)
	var prompt := Label.new()
	prompt.text = "Jak ma się nazywać ten punkt?"
	box.add_child(prompt)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "np. Studnia"
	_name_edit.text_submitted.connect(_on_name_submitted)
	box.add_child(_name_edit)
	_dialog.add_child(box)
	_dialog.confirmed.connect(_commit_point)
	_dialog.canceled.connect(_cancel_point)
	get_editor_interface().get_base_control().add_child(_dialog)
	print("[forest points] ready")


func _exit_tree() -> void:
	if _dock:
		remove_control_from_bottom_panel(_dock)
		_dock.queue_free()
	if _dialog:
		_dialog.queue_free()


func _handles(_object: Object) -> bool:
	var root := get_editor_interface().get_edited_scene_root()
	return root != null and str(root.scene_file_path).ends_with("maps/forest.tscn")


func _on_place_toggled(on: bool) -> void:
	_placing = on


func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	if not _placing or (_dialog != null and _dialog.visible):
		return EditorPlugin.AFTER_GUI_INPUT_PASS
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not event.alt_pressed:
		var hit := _hit_terrain(camera, event.position)
		if hit == Vector3.INF:
			return EditorPlugin.AFTER_GUI_INPUT_PASS
		_pending = hit
		_name_edit.text = ""
		_dialog.popup_centered(Vector2i(360, 150))
		_name_edit.call_deferred("grab_focus")
		return EditorPlugin.AFTER_GUI_INPUT_STOP
	return EditorPlugin.AFTER_GUI_INPUT_PASS


func _hit_terrain(camera: Camera3D, screen_pos: Vector2) -> Vector3:
	var root := get_editor_interface().get_edited_scene_root()
	if root == null:
		return Vector3.INF
	var terrain := root.get_node_or_null("Terrain3D") as Terrain3D
	if terrain == null or terrain.data == null:
		return Vector3.INF
	var from := camera.project_ray_origin(screen_pos)
	var dir := camera.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001 and from.y > 40.0:
		return Vector3.INF
	var prev := from
	for i in range(1, 520):
		var point := from + dir * (float(i) * 0.8)
		var height := terrain.data.get_height(point)
		if is_nan(height):
			prev = point
			continue
		if prev.y >= terrain.data.get_height(prev) and point.y <= height:
			var hit := point
			hit.y = height
			return hit
		if point.y <= height:
			return Vector3(point.x, height, point.z)
		prev = point
	return Vector3.INF


func _on_name_submitted(_text: String) -> void:
	_dialog.hide()
	_commit_point()


func _commit_point() -> void:
	if _pending == Vector3.INF:
		return
	var root := get_editor_interface().get_edited_scene_root()
	if root == null:
		return
	var point_name := _name_edit.text.strip_edges()
	if point_name.is_empty():
		point_name = "Punkt"
	var folder := root.get_node_or_null("Punkty") as Node3D
	if folder == null:
		folder = Node3D.new()
		folder.name = "Punkty"
		root.add_child(folder)
		folder.owner = root
	var marker := Marker3D.new()
	marker.name = _unique_name(folder, point_name)
	folder.add_child(marker)
	marker.owner = root
	marker.global_position = _pending + Vector3(0.0, 0.15, 0.0)
	var label := Label3D.new()
	label.name = "Nazwa"
	label.text = point_name
	label.font_size = 64
	label.pixel_size = 0.012
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1.0, 0.92, 0.55)
	label.outline_size = 8
	label.position = Vector3(0.0, 2.4, 0.0)
	marker.add_child(label)
	label.owner = root
	get_editor_interface().mark_scene_as_unsaved()
	_pending = Vector3.INF


func _cancel_point() -> void:
	_pending = Vector3.INF


func _unique_name(folder: Node, point_name: String) -> String:
	var base := point_name.validate_node_name()
	if base.is_empty():
		base = "Punkt"
	if folder.get_node_or_null(base) == null:
		return base
	var i := 2
	while folder.get_node_or_null("%s_%d" % [base, i]) != null:
		i += 1
	return "%s_%d" % [base, i]
