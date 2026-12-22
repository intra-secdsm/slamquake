class_name WarmUp
extends Node3D
## Gets ready what a first match, or a first look round the roster, shows for the first time: hits, pyro, confetti, belts
## and the headgear and scenery with shaders of their own. On the first start the graphics driver takes up to a second
## and a half for one of these, and the picture would stand still when it turns up. The big screen and the camera flashes
## of the arena are here as well: they can't wait until the driver has got through all the rest of it.
##
## Nothing in here is ever seen. The engine asks for the shaders of everything in the scene, hidden or not, and the
## driver compiles them on other threads; only what is drawn has to wait for them. The loading screen (ui/boot.gd) puts
## this into the menu's 3D scene, calls work() once per frame and removes it once the driver is done. Whatever has to
## stay compiled is held by its own script.

const STYLES := ["flames", "classic", "fireworks", "sparks"]      # the longest first

var _jobs: Array[Callable] = []
var _total := 0


## `everything`: also what not every session shows, to fill the caches at the first start.
func _init(everything: bool) -> void:
	visible = false
	_jobs = [_show_picture, _flash]
	for style: String in STYLES:
		_jobs.append(Pyro.prewarm.bind(self, style))
	_jobs.append_array([
		HitFx.spawn.bind(self, Vector3.ZERO, true),
		HitFx.dust.bind(self, Vector3.UP * Ring.canvas_height(), 1.0, true),
		_throw_confetti,
	])
	if everything:
		_jobs.append_array([
			_wear.bind(WrestlerModel.CREST_SCENE, WrestlerModel.CREST_SHADER),
			_wear.bind(WrestlerModel.OVERCLOCK_SCENE, WrestlerModel.OPTIC_SHADER),
			_wear.bind(WrestlerModel.BELTS, WrestlerModel.BELT_SHADER),
			_wear.bind(WrestlerModel.HEADLINERS, WrestlerModel.HEADLINER_SHADER),
			_speck.bind(Surfaces.LIVE.water),
			_speck.bind(Surfaces.LIVE.flame),
		])
	_total = _jobs.size()


## Do one thing. False when nothing is left.
func work() -> bool:
	if _jobs.is_empty():
		return false
	(_jobs.pop_front() as Callable).call()
	return true


func progress() -> float:
	return 1.0 - float(_jobs.size()) / _total


## A piece of headgear or a belt, with its shader but nobody in it.
func _wear(scene: PackedScene, shader: Shader) -> void:
	var piece := scene.instantiate()
	var material := ShaderMaterial.new()
	material.shader = shader
	for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
	add_child(piece)


## A speck of the sea or of a torch. What the driver compiles depends on what is stored with each corner, so it has the
## same as the arenas' models.
func _speck(shader: Shader) -> void:
	var speck := SurfaceTool.new()
	speck.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector3 in [Vector3.ZERO, Vector3.UP, Vector3.RIGHT]:
		speck.set_normal(Vector3.BACK)
		speck.set_tangent(Plane(1, 0, 0, 1))
		speck.set_color(Color.WHITE)
		speck.set_uv(Vector2.ZERO)
		speck.set_uv2(Vector2.ZERO)
		speck.add_vertex(corner)
	speck.index()
	var material := ShaderMaterial.new()
	material.shader = shader
	var piece := MeshInstance3D.new()
	piece.mesh = speck.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	piece.material_override = material
	add_child(piece)


func _show_picture() -> void:
	var picture := Titantron.new()
	add_child(picture)
	var screen := MeshInstance3D.new()
	screen.mesh = QuadMesh.new()
	screen.material_override = picture.screen_material()
	add_child(screen)


func _flash() -> void:
	add_child(Crowd.flashes(Vector3.ONE, 1))


func _throw_confetti() -> void:
	var burst := CPUParticles3D.new()
	burst.mesh = ClosingShot.foil()
	add_child(burst)
