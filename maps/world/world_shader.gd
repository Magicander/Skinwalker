@tool
extends RefCounted
## Loads a world shader. In the editor it returns a copy that does not move:
## any shader using TIME makes the editor redraw all the time, and that takes
## the graphics card away from the running game.

static var _still := {}


static func fetch(path: String) -> Shader:
	var shader: Shader = load(path)
	if not Engine.is_editor_hint():
		return shader
	if not _still.has(path):
		var code := shader.code
		var include := RegEx.create_from_string("#include \"([^\"]+)\"")
		var found := include.search(code)
		while found:
			var part: ShaderInclude = load(found.get_string(1))
			code = code.replace(found.get_string(), part.code)
			found = include.search(code)
		var copy := Shader.new()
		copy.code = RegEx.create_from_string("\\bTIME\\b").sub(code, "0.0", true)
		_still[path] = copy
	return _still[path]
