class_name Ring
extends Node3D
## Ring + ringside: generated visuals, dynamic ropes and collision.
## Dimensions come from res://data/ring_spec.json (shared with the Blender generator).

const RING_SCENE := preload("res://assets/generated/ring.glb")
const SPEC_PATH := "res://data/ring_spec.json"

static var _spec: Dictionary = {}

var ropes: RingRopes


# Two simultaneous landings (e.g. tag matches). Keep collision and gameplay
# roots flat. Only the displayed mat and the bodies resting on it move.
const SETTLE := 0.56
var _cloth := ShaderMaterial.new()
var _pulses: Array[Vector4] = []  # x, z, peak, age
var canvas_pose := PackedVector4Array([Vector4.ZERO, Vector4.ZERO])


func land(at: Vector3, strength: float) -> void:
	if strength < 1.0 or not is_equal_approx(at.y, canvas_height()) or not is_inside(at):
		return
	var peak := clampf(strength * 0.06, 0.05, 0.12)
	if _pulses.size() == 2:
		_pulses.pop_front()
	_pulses.append(Vector4(at.x, at.z, peak, 0.0))
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	var pose := PackedVector4Array([Vector4.ZERO, Vector4.ZERO])
	for i in range(_pulses.size() - 1, -1, -1):
		var pulse := _pulses[i]
		pulse.w += delta
		if pulse.w >= SETTLE:
			_pulses.remove_at(i)
			continue
		_pulses[i] = pulse
		# Fast compression, smaller overshoot and a damped return to rest.
		var depth := -pulse.z * 1.55 * sin(25.0 * pulse.w) * exp(-8.0 * pulse.w)
		pose[i] = Vector4(pulse.x, pulse.y, depth, 0.77 + pulse.w * 1.65)
	show_canvas(pose)
	if _pulses.is_empty():
		set_physics_process(false)


func show_canvas(pose: PackedVector4Array) -> void:
	canvas_pose = pose
	_cloth.set_shader_parameter("pulses", pose)


## Match canvas.gdshader at the point supporting a wrestler.
func surface_offset(point: Vector3) -> float:
	var y := 0.0
	for pulse in canvas_pose:
		if pulse.w > 0.0:
			var r := Vector2(point.x - pulse.x, point.z - pulse.y).length_squared()
			y += pulse.z * exp(-r / (pulse.w * pulse.w))
	var edge := canvas_half() - maxf(absf(point.x), absf(point.z))
	return clampf(y, -0.12, 0.06) * smoothstep(0.08, 0.65, edge)


static func spec() -> Dictionary:
	if _spec.is_empty():
		_spec = JSON.parse_string(FileAccess.get_file_as_string(SPEC_PATH))
	return _spec


static func canvas_height() -> float:
	return spec()["mat_height"]


## True if a point (x/z) is inside the ropes.
static func canvas_half() -> float:
	return spec()["canvas_half"]


## True if a point is beyond the apron (on the arena floor side).
static func is_outside(p: Vector3) -> bool:
	return maxf(absf(p.x), absf(p.z)) > canvas_half()


static func is_inside(p: Vector3) -> bool:
	var e: float = spec()["post_half"]
	return absf(p.x) < e and absf(p.z) < e


## Turnbuckle corner positions on the canvas, in ring space (index 0..3).
static func corner(i: int) -> Vector3:
	var e: float = spec()["post_half"] - 0.35
	var signs := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	return Vector3(signs[i].x * e, canvas_height(), signs[i].y * e)


func _ready() -> void:
	var scene := RING_SCENE.instantiate()
	add_child(scene)
	Surfaces.dress(scene)
	_cloth.shader = preload("res://ring/canvas.gdshader")
	_cloth.set_shader_parameter("half_width", canvas_half())
	_cloth.set_shader_parameter("post_half", spec()["post_half"])
	_cloth.set_shader_parameter("top", canvas_height())
	_cloth.set_shader_parameter("ink", preload("res://assets/generated/textures/ring_print.png"))
	_cloth.set_shader_parameter("life", preload("res://assets/generated/textures/ring_canvas.png"))
	_cloth.set_shader_parameter("weave", Surfaces.WEAVE)
	var surface := scene.find_child("ring", true, false) as MeshInstance3D
	for i in surface.mesh.get_surface_count():
		if surface.mesh.surface_get_material(i).resource_name == "canvas":
			surface.set_surface_override_material(i, _cloth)
	show_canvas(canvas_pose)
	set_physics_process(false)
	ropes = RingRopes.new()
	ropes.name = "Ropes"
	add_child(ropes)
	ropes.setup(spec())
	_build_collision()


func _build_collision() -> void:
	var s := spec()
	var ch: float = s["canvas_half"]
	var mh: float = s["mat_height"]
	var body := StaticBody3D.new()
	body.name = "Collision"
	add_child(body)
	_box(body, Vector3(0, mh / 2, 0), Vector3(ch * 2, mh, ch * 2))
	_box(body, Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	# steel steps on two corners (mirrors blender/wrestle_gen/ring.py)
	for sx in [-1, 1]:
		for i in 3:
			var h: float = mh * (i + 1) / 3.0
			var depth := 0.36 * (3 - i)
			_box(body, Vector3(sx * (ch + depth / 2), h / 2, sx * (float(s["post_half"]) - 0.75)),
				Vector3(depth, h, float(s["steps_width"])))
	# barricade, with the entrance aisle gap on the -z side
	var bh: float = s["barricade_height"]
	var bhalf: float = s["barricade_half"]
	var aisle: float = s["aisle_width"]
	for sx in [-1, 1]:
		_box(body, Vector3(sx * bhalf, bh / 2, 0), Vector3(0.1, bh, bhalf * 2))
	_box(body, Vector3(0, bh / 2, bhalf), Vector3(bhalf * 2, bh, 0.1))
	var seg := bhalf - aisle / 2
	for sx in [-1, 1]:
		_box(body, Vector3(sx * (aisle / 2 + seg / 2), bh / 2, -bhalf), Vector3(seg, bh, 0.1))
	var ph: float = s["post_half"]
	var top: float = mh + s["post_top"]
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var shape := CylinderShape3D.new()
			shape.radius = s["post_radius"] + 0.05
			shape.height = top
			var cs := CollisionShape3D.new()
			cs.shape = shape
			cs.position = Vector3(sx * ph, top / 2, sz * ph)
			body.add_child(cs)


func _box(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = center
	body.add_child(cs)
