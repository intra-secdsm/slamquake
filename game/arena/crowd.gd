class_name Crowd
extends Node3D
## The fans: a few thousand instanced low-poly figures standing on the arena's seating
## tiers (positions from ring_spec.json "arena"), animated in a vertex shader. Set
## `excitement` (0..1) and they go from milling about to bouncing with their arms up.
## Includes fan signs and camera flashes that pop more on big moments.

enum Reaction { NONE, GASP, ROAR, TITLE }

const FAN_SPACING := 0.56
const SIGN_SHARE := 0.07
const INSTANCE_STRIDE := 16
const SHIRTS := [Color("ff2bd6"), Color("00e5ff"), Color("ffd400"), Color("7dff3a"), Color("f0f0f0"),
	Color("202020"), Color("d03030"), Color("3050d0"), Color("ff8c1a"), Color("8a2be2")]

var excitement := 0.3:
	set(v):
		excitement = clampf(v, 0.0, 1.0)
		if _fans:
			_fan_mat.set_shader_parameter("excitement", excitement)
			_sign_mat.set_shader_parameter("excitement", excitement)
			_update_flashes()
var venue := "tv"
var fan_count := 0
var rows := int(Ring.spec()["arena"]["rows"])

var _fans: MultiMeshInstance3D
var _fan_mat := ShaderMaterial.new()
var _sign_mat := ShaderMaterial.new()
var _cameras: Node3D
var _flashes: Array[GPUParticles3D] = []
var _flash := 0.0
var _reaction := Reaction.NONE
var _elapsed := 0.0
var _duration := 0.0
var _target := Vector3.ZERO
var _pose := Vector3.ZERO


func _ready() -> void:
	_fan_mat.shader = preload("res://arena/crowd.gdshader")
	_sign_mat.shader = preload("res://arena/sign.gdshader")
	var spots := _seat_positions()
	var instances := _instances(spots)
	var fans := MultiMesh.new()
	fans.transform_format = MultiMesh.TRANSFORM_3D
	fans.use_custom_data = true
	fans.mesh = _fan_mesh()
	fans.instance_count = spots.size()
	fans.buffer = instances[0]
	fan_count = spots.size()
	_fans = MultiMeshInstance3D.new()
	_fans.multimesh = fans
	_fans.extra_cull_margin = 0.65
	_fans.material_override = _fan_mat
	_fans.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fans)

	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(0.77, 0.45)
	sm.mesh = quad
	sm.instance_count = int(instances[1].size() / float(INSTANCE_STRIDE))
	sm.buffer = instances[1]
	var sign_node := MultiMeshInstance3D.new()
	sign_node.name = "Signs"
	sign_node.multimesh = sm
	sign_node.extra_cull_margin = 2.5
	sign_node.material_override = _sign_mat
	sign_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sign_node)
	_build_flashes()
	Settings.changed.connect(_update_flashes)
	excitement = excitement


## Build the instance buffers on the CPU before uploading each one in a single call.
## Each row holds a 3x4 transform followed by RGB and a shared motion seed.
func _instances(spots: Array[Transform3D]) -> Array[PackedFloat32Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1990
	var fans := PackedFloat32Array()
	var signs := PackedFloat32Array()
	for t in spots:
		var seed := rng.randf()
		var shirt: Color = SHIRTS[rng.randi() % SHIRTS.size()]
		# Small blocks of home colours, without consuming another random
		# number or changing which fans hold signs.
		if fposmod(seed * 17.0, 1.0) < 0.23:
			var section := floori(atan2(t.origin.z, t.origin.x) * 5.0)
			shirt = Venues.COLORS[venue][posmod(section, 2)]
		# The integer bit tells the fan shader to hold both arms up.
		if rng.randf() < SIGN_SHARE:
			seed += 1.0
			var board := Color.from_hsv(rng.randf(), rng.randf_range(0.0, 0.8), 1.0)
			_append_instance(signs, t, board, seed)
		_append_instance(fans, t, shirt, seed)
	return [fans, signs]


func _append_instance(buffer: PackedFloat32Array, t: Transform3D, colour: Color, seed: float) -> void:
	var b := t.basis
	buffer.append_array(PackedFloat32Array([
		b.x.x, b.y.x, b.z.x, t.origin.x,
		b.x.y, b.y.y, b.z.y, t.origin.y,
		b.x.z, b.y.z, b.z.z, t.origin.z,
		colour.r, colour.g, colour.b, seed]))


## One envelope for the entire stand. The shader staggers movement by fan and row.
func react(cue: Reaction) -> void:
	# Hide even particles already in flight, without changing individual flash settings.
	_cameras.visible = cue != Reaction.GASP
	_reaction = cue
	_elapsed = 0.0
	_target = Vector3.ZERO
	match cue:
		Reaction.GASP:
			_duration = Referee.COUNT_PERIOD
			_target.x = 1.0
		Reaction.ROAR:
			_duration = 1.55
			_target.y = 1.0
		Reaction.TITLE:
			_duration = 3.0
			_target.z = 1.0
		Reaction.NONE: _duration = 0.0
	_update_flashes()


func _animate_reaction(delta: float) -> void:
	_elapsed += delta
	if _reaction != Reaction.NONE and _elapsed >= _duration:
		react(Reaction.NONE)
	var weight := smoothstep(0.0, 0.25, _duration - _elapsed)
	_pose = _pose.move_toward(_target * weight, delta * 8.0)
	var motion := Vector4(_pose.x, _pose.y, _pose.z, _elapsed if _reaction != Reaction.NONE else 0.0)
	_fan_mat.set_shader_parameter("reaction", motion)
	_sign_mat.set_shader_parameter("reaction", motion)
	_update_flashes()


## A burst of camera flashes and a brightening of the crowd (finishers, near falls).
func pop(amount: float = 1.0) -> void:
	if Settings.reduce_flashes:
		return
	_flash = maxf(_flash, amount)
	_update_flashes()


## Camera flashes follow the excitement, and all go off together for as long as a pop lasts
## (the match sets the excitement every frame, which must not cut the burst short).
func _update_flashes() -> void:
	if Settings.reduce_flashes and _flash > 0.0:
		_flash = 0.0
		_fan_mat.set_shader_parameter("flash", 0.0)
	for f in _flashes:
		f.visible = not Settings.reduce_flashes
		f.amount_ratio = 1.0 if _flash > 0.0 else 0.08 + 0.92 * excitement * excitement
		if _reaction == Reaction.TITLE and _flash <= 0.0:
			# Two swells of camera activity during the victory fanfare.
			var swell := 0.5 + 0.5 * cos(_elapsed * TAU / 1.5)
			f.amount_ratio = lerpf(f.amount_ratio * 0.35, 1.0, swell)


func _process(delta: float) -> void:
	if _reaction != Reaction.NONE or _pose != Vector3.ZERO:
		_animate_reaction(delta)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 1.5)
		_fan_mat.set_shader_parameter("flash", _flash)
		if _flash <= 0.0:
			excitement = excitement


func _seat_positions() -> Array[Transform3D]:
	var a: Dictionary = Ring.spec()["arena"]
	var inner: float = a["stands_inner"]
	var depth: float = a["row_depth"]
	var rise: float = a["row_rise"]
	var gap: float = float(a["stage_half_width"]) + 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var out: Array[Transform3D] = []
	for r in rows:
		var d := inner + r * depth + depth * 0.5
		var y := (r + 1) * rise
		var half := d + depth * 0.5
		for side in 4:
			# side 0: +z (behind the hard cam), 1: +x, 2: -z (stage end), 3: -x
			var n := int(2.0 * half / FAN_SPACING)
			for k in n:
				var along := -half + (k + 0.5) * FAN_SPACING + rng.randf_range(-0.12, 0.12)
				if side == 2 and absf(along) < gap:
					continue
				if rng.randf() < 0.07:
					continue        # empty seat
				var local := Vector3(along, y, d + rng.randf_range(-0.12, 0.12))
				var basis := Basis(Vector3.UP, side * PI / 2.0)
				var pos := basis * local
				# face the ring (fans look toward the centre, +Z of the fan mesh)
				var face := Basis(Vector3.UP, atan2(-pos.x, -pos.z) + rng.randf_range(-0.25, 0.25))
				var s := rng.randf_range(0.9, 1.08)
				# Keep each board and its holder in the same local frame.
				var width := 0.83 + 0.28 * fposmod(along * 3.71 + r * 0.37, 1.0)
				out.append(Transform3D(face.scaled_local(Vector3(width, s, s)), pos))
	return out


## The whole stand is a single indexed mesh instanced at each seat. Profile points
## are (height, half width, half depth). UV carries the part ID and moving arm side.
func _fan_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		_profile(st, Vector3(0.095 * side, 0, 0), [
			Vector3(0.0, 0.079, 0.145), Vector3(0.10, 0.070, 0.092),
			Vector3(0.39, 0.074, 0.080), Vector3(0.80, 0.096, 0.11)], 0.0)
		var shoulder := Vector3(0.212 * side, 1.31, 0)
		_profile(st, shoulder, [Vector3(-0.185, 0.066, 0.069), Vector3(0, 0.078, 0.085),
			Vector3(0.051, 0.038, 0.042)], 1.0, side)
		_profile(st, shoulder, [Vector3(-0.635, 0.038, 0.039), Vector3(-0.575, 0.064, 0.065),
			Vector3(-0.51, 0.039, 0.04),
			Vector3(-0.32, 0.053, 0.066), Vector3(-0.16, 0.058, 0.062)], 2.0, side)
	_profile(st, Vector3.ZERO, [Vector3(0.76, 0.211, 0.158), Vector3(0.99, 0.175, 0.122),
		Vector3(1.31, 0.237, 0.143), Vector3(1.385, 0.092, 0.09)], 1.0)
	_profile(st, Vector3.ZERO, [Vector3(1.36, 0.068, 0.068), Vector3(1.47, 0.073, 0.072)], 2.0)
	_profile(st, Vector3(0, 0, 0.02), [Vector3(1.414, 0.065, 0.093),
		Vector3(1.515, 0.11, 0.12), Vector3(1.604, 0.104, 0.115),
		Vector3(1.66, 0.068, 0.08)], 3.0)
	st.generate_normals()
	st.index()
	return st.commit()


func _profile(st: SurfaceTool, origin: Vector3, rows: Array[Vector3], part: float, side := 0.0) -> void:
	const SIDES := 8
	st.set_uv(Vector2(part, side))
	var lower: Array[Vector3] = []
	for j in rows.size():
		var row := rows[j]
		var upper: Array[Vector3] = []
		for i in SIDES:
			var a := TAU * (i + 0.5) / SIDES
			upper.append(origin + Vector3(row.y * sin(a), row.x, row.z * cos(a)))
		for i in SIDES:
			var k := (i + 1) % SIDES
			if j > 0:
				for v in [lower[i], upper[i], lower[k], lower[k], upper[i], upper[k]]:
					st.add_vertex(v)
			if j == 0 or j == rows.size() - 1:
				st.add_vertex(origin + Vector3.UP * row.x)
				st.add_vertex(upper[i if j == 0 else k])
				st.add_vertex(upper[k if j == 0 else i])
		lower = upper


func _build_flashes() -> void:
	_cameras = Node3D.new()
	add_child(_cameras)
	var a: Dictionary = Ring.spec()["arena"]
	var inner: float = a["stands_inner"]
	var span := rows * float(a["row_depth"])
	var hgt := rows * float(a["row_rise"])
	for side in 4:
		var p := GPUParticles3D.new()
		p.amount = 60
		p.lifetime = 1.4
		p.explosiveness = 0.0
		p.randomness = 1.0
		p.local_coords = false
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(inner + span, hgt * 0.5, span * 0.5)
		pm.gravity = Vector3.ZERO
		pm.direction = Vector3.UP
		pm.initial_velocity_min = 0.0
		pm.initial_velocity_max = 0.0
		var curve := Curve.new()
		curve.add_point(Vector2(0.0, 1.0))
		curve.add_point(Vector2(0.05, 0.0))
		curve.add_point(Vector2(1.0, 0.0))
		var ct := CurveTexture.new()
		ct.curve = curve
		pm.scale_curve = ct
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.18, 0.18)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.albedo_color = Color(1.4, 1.4, 1.5)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = _flash_texture()
		q.material = mat
		p.draw_pass_1 = q
		var basis := Basis(Vector3.UP, side * PI / 2.0)
		p.position = basis * Vector3(0, hgt * 0.5 + 1.6, inner + span * 0.5)
		p.rotation.y = side * PI / 2.0
		p.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80))
		_cameras.add_child(p)
		_flashes.append(p)


static var _flash_tex: Texture2D

static func _flash_texture() -> Texture2D:
	if _flash_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_flash_tex = t
	return _flash_tex
