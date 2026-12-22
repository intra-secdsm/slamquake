extends GutTest
## fx/shader_list.tres must hold every shader of the game: the exporter compiles what it finds there, and what is missing
## is compiled on the player's machine instead, at the first start or in the middle of the first match.

const LIST := "res://fx/shader_list.tres"
## How many built-in materials each script makes. _made_in_code() must show every one of them to the test.
const MAKERS := {
	"res://arena/crowd.gd": 2,
	"res://arena/titantron.gd": 1,
	"res://fx/hit_fx.gd": 2,
	"res://fx/pyro.gd": 8,
	"res://match/closing_shot.gd": 1,
}

var _materials: Array[Material] = (load(LIST) as ShaderList).materials


func test_every_shader_file_is_listed_once() -> void:
	var listed: Array[String] = []
	for m in _materials:
		if m is ShaderMaterial:
			listed.append((m as ShaderMaterial).shader.resource_path)
	var files := _files("res://", "gdshader")
	for path in files:
		assert_true(path in listed, "%s has a ShaderMaterial in %s" % [path, LIST])
	assert_eq(listed.size(), files.size(), "each shader is listed once")


func test_every_shader_is_made_behind_the_loading_screen() -> void:
	var made := Array(ShaderWarmup.MENU + ShaderWarmup.MATCH + ShaderWarmup.RARE)
	made.append_array(["fx/wrestler_body", "fx/wrestler_gear", "fx/wrestler_body_low", "fx/wrestler_gear_low"])
	var files: Array = _files("res://", "gdshader").map(func(f: String) -> String:
		return f.trim_prefix("res://").trim_suffix(".gdshader"))
	made.sort()
	files.sort()
	assert_eq(made, files, "core/shader_warmup.gd names each of them once")


func test_built_in_materials_are_listed() -> void:
	var listed := {}
	for m in _materials:
		if not m is ShaderMaterial:
			listed[_kind(m)] = true
	var made := {}
	for m in _made_in_code():
		made[_kind(m)] = true
	for kind: String in made:
		assert_true(kind in listed, "%s has one like this: %s" % [LIST, kind])
	for kind: String in listed:
		assert_true(kind in made, "the game still makes one like this in %s: %s" % [LIST, kind])


func test_no_script_makes_a_material_unseen() -> void:
	var maker := RegEx.create_from_string(
		"\\b(\\w+Material3D|ParticleProcessMaterial|CanvasItemMaterial|FogMaterial|\\w+SkyMaterial|Shader|Label3D|\\w*Sprite3D)\\.new\\(")
	var found := {}
	for path in _files("res://", "gd"):
		var count := maker.search_all(FileAccess.get_file_as_string(path)).size()
		if count > 0:
			found[path] = count
	assert_eq_deep(found, MAKERS)      # a new one: show it in _made_in_code(), then count it in MAKERS


func test_desktop_exports_bake_the_shaders() -> void:
	var presets := ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	for preset in presets.get_sections():
		if presets.get_value(preset, "platform", "") in ["Linux", "Windows Desktop"]:
			assert_true(presets.get_value(preset + ".options", "shader_baker/enabled", false), preset + " bakes the shaders")


## Everything that builds its materials from Godot's own ones, on show.
func _made_in_code() -> Array[Material]:
	var stage := Node3D.new()
	add_child_autofree(stage)
	stage.add_child(Arena.new("tv"))
	var pyro: Pyro
	for style: String in Roster.PYRO_STYLES:
		pyro = Pyro.fire(stage, Vector3.ZERO, Color.RED, style)
	pyro._shell(Vector3.ZERO, Vector3.UP, Color.RED)       # these two come later in the show
	pyro._star_burst(Vector3.UP, Color.RED)
	HitFx.spawn(stage, Vector3.UP, true)
	HitFx.dust(stage, Vector3.UP * Ring.canvas_height(), 1.0, true)
	var closing := ClosingShot.new()
	autofree(closing._camera)       # it joins the tree when the shot begins
	stage.add_child(closing)
	closing._confetti(Color.RED, true)

	var out: Array[Material] = []
	for n: GeometryInstance3D in stage.find_children("*", "GeometryInstance3D", true, false):
		var meshes: Array[Mesh] = []
		out.append(n.material_override)
		if n is GPUParticles3D:
			out.append(n.process_material)
			for i in n.draw_passes:
				meshes.append(n.get_draw_pass_mesh(i))
		elif n is MultiMeshInstance3D:
			meshes.append(n.multimesh.mesh)
		elif n is MeshInstance3D or n is CPUParticles3D:
			meshes.append(n.mesh)
		for mesh in meshes:
			for i in mesh.get_surface_count():
				out.append(mesh.surface_get_material(i))
	# a material with a path was saved in a scene, where the exporter finds it by itself
	return out.filter(func(m: Material) -> bool: return m and not m is ShaderMaterial and m.resource_path.is_empty())


## What Godot writes the shader of a built-in material from: the switches that are set and, for particles, which curves
## and ramps there are.
func _kind(m: Material) -> String:
	var parts := [m.get_class()]
	for p in m.get_property_list():
		if not p.usage & PROPERTY_USAGE_STORAGE or p.name in ["resource_local_to_scene", "render_priority"]:
			continue
		var value: Variant = m.get(p.name)
		if p.type in [TYPE_BOOL, TYPE_INT] and value != ClassDB.class_get_property_default_value(m.get_class(), p.name):
			parts.append("%s=%s" % [p.name, value])
		elif value is Texture2D and m is ParticleProcessMaterial:
			parts.append("%s=%s" % [p.name, value.get_class()])
	return " ".join(parts)


## The game's own files of a type, without the tests, add-ons and development scenes.
func _files(dir: String, extension: String) -> Array[String]:
	var out: Array[String] = []
	for d in DirAccess.get_directories_at(dir):
		if d not in ["addons", "dev", "tests"] and not d.begins_with("."):
			out.append_array(_files(dir.path_join(d), extension))
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == extension:
			out.append(dir.path_join(f))
	return out
