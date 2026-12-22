class_name Crowd
extends Node3D
## The fans: a few thousand people standing on the arena's seating tiers (positions from
## ring_spec.json "arena"). A dozen dressed figures (blender/wrestle_gen/crowd.py) are drawn over and
## over in other colours, sizes and movements: a texture holds the bones of every frame of the crowd's
## animations, and the shader bends each fan by it. Set `excitement` (0..1) and they go from milling
## about to bouncing with their arms up. Rows near the ring use finer meshes than those at the back.
## Includes fan signs, foam fingers and camera flashes that pop more on big moments.

enum Reaction { NONE, GASP, ROAR, TITLE }

const FAN_SPACING := 0.56
const STAIRS_CLEAR := 0.16      ## elbow room between the stairs and the nearest fan
const SIGN_SHARE := 0.07
const INSTANCE_STRIDE := 16
const FOAM_SHARE := 0.03
const PEOPLE := preload("res://assets/generated/crowd.glb")
const MOVES := "res://assets/generated/crowd.json"
const MOTION := preload("res://assets/generated/textures/crowd_motion.exr")
## How many of a hundred fans are each figure, and how big the children are.
const FIGURES := {"tee": 14, "cap": 12, "hoodie": 9, "tank": 6, "flannel": 9, "varsity": 8, "ponytail": 10, "perm": 8,
	"denim": 9, "bob": 8, "boy": 4, "girl": 3}
const CHILDREN := {"boy": 0.74, "girl": 0.71}
## The first row of each zone, and the mesh it is drawn with in high and in low quality.
const ZONES := [0, 3, 9]
const DETAIL := [["near", "mid", "far"], ["far", "tiny", "tiny"]]
const SHIRTS := [Color("ff2bd6"), Color("00e5ff"), Color("ffd400"), Color("7dff3a"), Color("f0f0f0"),
	Color("202020"), Color("d03030"), Color("3050d0"), Color("ff8c1a"), Color("8a2be2")]

var excitement := 0.3:
	set(v):
		excitement = clampf(v, 0.0, 1.0)
		if fan_count > 0:
			_fan_mat.set_shader_parameter("excitement", excitement)
			_sign_mat.set_shader_parameter("excitement", excitement)
			_update_flashes()
var venue := "tv"
var fan_count := 0
var rows := int(Ring.spec()["arena"]["rows"])

## How bright the ring is, as seen from the stands, and the coloured lamps behind them.
var spill := 1.0:
	set(v):
		spill = v
		_fan_mat.set_shader_parameter("spill", v)
		_sign_mat.set_shader_parameter("spill", v)
var house := 1.0:
	set(v):
		house = v
		_fan_mat.set_shader_parameter("house", v)

static var _meshes := {}

var _groups: Array[Dictionary] = []     # {node, figure, zone}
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
	_load_people()
	var tint: Array = Venues.COLORS[venue]
	_fan_mat.set_shader_parameter("house_a", tint[0])
	_fan_mat.set_shader_parameter("house_b", tint[1])
	_fan_mat.set_shader_parameter("faces", preload("res://assets/generated/textures/crowd_faces.png"))
	_fan_mat.set_shader_parameter("prints", preload("res://assets/generated/textures/crowd_prints.png"))
	_fan_mat.set_shader_parameter("folds", preload("res://assets/generated/textures/folds_detail.png"))
	_sign_mat.set_shader_parameter("lettering", preload("res://assets/generated/textures/crowd_signs.png"))
	var spots := _seat_positions()
	var instances := _instances(spots)
	fan_count = spots.size()
	_seat_fans(instances[0])

	var quad := QuadMesh.new()
	quad.size = Vector2(0.77, 0.44)
	quad.subdivide_width = 3
	var signs := _multimesh("Signs", quad, instances[1], _sign_mat)
	signs.extra_cull_margin = 2.5
	_build_flashes()
	Settings.changed.connect(_update_flashes)
	Settings.changed.connect(_apply_quality)
	excitement = excitement


## The meshes by name, and the crowd's movements as the shaders want them.
func _load_people() -> void:
	if _meshes.is_empty():
		var scene := PEOPLE.instantiate()
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mesh.name)] = mesh.mesh
		scene.free()
	var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MOVES))
	var clips := PackedVector4Array()
	for clip: Dictionary in moves.clips:
		clips.append(Vector4(clip.start, clip.frames, clip.seconds, 0.0))
	var groups: Array[Vector2i] = []
	for group in ["calm", "lively", "gasp", "roar", "title", "sign"]:
		groups.append(Vector2i(moves.groups[group][0], moves.groups[group][1]))
	for mat: ShaderMaterial in [_fan_mat, _sign_mat]:
		mat.set_shader_parameter("motion", MOTION)
		mat.set_shader_parameter("clips", clips)
		mat.set_shader_parameter("groups", groups)


## Which of the figures sits behind a seed. Signs are held by grown-ups.
static func figure(seed: float) -> String:
	var at := fposmod(seed * 977.3, 1.0) * (93.0 if seed >= 1.0 else 100.0)
	for who: String in FIGURES:
		at -= FIGURES[who]
		if at < 0.0:
			return who
	return "girl"


## One MultiMesh for every figure on each side of the ring and in each zone, so that whatever the camera
## doesn't see is skipped as a whole.
func _seat_fans(buffer: PackedFloat32Array) -> void:
	var rise: float = Ring.spec()["arena"]["row_rise"]
	var sorted := {}
	for i in range(0, buffer.size(), INSTANCE_STRIDE):
		var at := Vector3(buffer[i + 3], buffer[i + 7], buffer[i + 11])
		var seed := buffer[i + 15]
		var row := roundi(at.y / rise) - 1
		var zone := 0
		while zone + 1 < ZONES.size() and row >= ZONES[zone + 1]:
			zone += 1
		var side := (0 if at.z > 0.0 else 2) if absf(at.z) > absf(at.x) else (1 if at.x > 0.0 else 3)
		var names := ["fan_" + figure(seed)]
		if seed < 1.0 and fposmod(seed * 311.7, 1.0) < FOAM_SHARE:
			names.append("foam_finger")
		for who: String in names:
			var key := Vector3i(zone, side, _figure_index(who))
			if not sorted.has(key):
				sorted[key] = [who, PackedFloat32Array()]
			sorted[key][1].append_array(buffer.slice(i, i + INSTANCE_STRIDE))
	for key: Vector3i in sorted:
		var node := _multimesh("%s_%d_%d" % [sorted[key][0], key.y, key.x], _figure_mesh(sorted[key][0], key.x), sorted[key][1], _fan_mat)
		# arms go up, and people jump
		node.extra_cull_margin = 0.9
		_groups.append({"node": node, "figure": sorted[key][0], "zone": key.x})


static func _figure_index(who: String) -> int:
	return FIGURES.keys().find(who.trim_prefix("fan_"))


## `mesh` goes in before the instances: the other way round, filling them in takes many times as long.
func _multimesh(title: String, mesh: Mesh, buffer: PackedFloat32Array, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.mesh = mesh
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.instance_count = int(buffer.size() / float(INSTANCE_STRIDE))
	mm.buffer = buffer
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.layers = Arena.HOUSE_LAYER
	add_child(node)
	return node


func _figure_mesh(who: String, zone: int) -> Mesh:
	return _meshes["%s_%s" % [who, DETAIL[0 if Settings.high_quality else 1][zone]]]


func _apply_quality() -> void:
	for group in _groups:
		group.node.multimesh.mesh = _figure_mesh(group.figure, group.zone)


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
		var size: float = CHILDREN.get(figure(seed), 1.0)
		_append_instance(fans, Transform3D(t.basis.scaled_local(Vector3.ONE * size), t.origin), shirt, seed)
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


## Where the stairs cut through a row that reaches `half` metres either way. blender/wrestle_gen/arena.py builds them
## by the same rule.
static func stairs(side: int, half: float) -> Array[float]:
	var a: Dictionary = Ring.spec()["arena"]
	var wide := float(a["stairs_half"])
	var inner := float(a["stage_half_width"]) + 1.2 if side == 2 else -1.0
	var out: Array[float] = []
	for i in range(-8, 8):
		var x := (i + 0.5) * float(a["stairs_every"])
		if absf(x) + wide < half - 0.7 and absf(x) - wide > inner:
			out.append(x)
	return out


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
			var steps := stairs(side, half)
			var clear := float(a["stairs_half"]) + STAIRS_CLEAR
			for k in n:
				var along := -half + (k + 0.5) * FAN_SPACING + rng.randf_range(-0.12, 0.12)
				if side == 2 and absf(along) < gap:
					continue
				if rng.randf() < 0.07:
					continue        # empty seat
				if steps.any(func(x: float) -> bool: return absf(along - x) < clear):
					continue
				var local := Vector3(along, y, d + rng.randf_range(-0.12, 0.12))
				var basis := Basis(Vector3.UP, side * PI / 2.0)
				var pos := basis * local
				# face the ring (fans look toward the centre, +Z of the fan mesh)
				var face := Basis(Vector3.UP, atan2(-pos.x, -pos.z) + rng.randf_range(-0.25, 0.25))
				var s := rng.randf_range(0.9, 1.08)
				# Keep each board and its holder in the same local frame.
				var width := s * (0.93 + 0.13 * fposmod(along * 3.71 + r * 0.37, 1.0))
				out.append(Transform3D(face.scaled_local(Vector3(width, s, s)), pos))
	return out


func _build_flashes() -> void:
	_cameras = Node3D.new()
	add_child(_cameras)
	var a: Dictionary = Ring.spec()["arena"]
	var inner: float = a["stands_inner"]
	var span := rows * float(a["row_depth"])
	var hgt := rows * float(a["row_rise"])
	var gap := float(a["stage_half_width"]) + 0.5
	# the side with the stage has two blocks of seats: [side, middle, half its width, flashes]
	var wing := (inner + span - gap) * 0.5
	for block: Array in [[0, 0.0, inner + span, 60], [1, 0.0, inner + span, 60], [3, 0.0, inner + span, 60],
			[2, -gap - wing, wing, 20], [2, gap + wing, wing, 20]]:
		var side: int = block[0]
		var p := flashes(Vector3(block[2], hgt * 0.5, span * 0.5), block[3])
		var basis := Basis(Vector3.UP, side * PI / 2.0)
		p.position = basis * Vector3(block[1], hgt * 0.5 + 1.6, inner + span * 0.5)
		p.rotation.y = side * PI / 2.0
		p.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80))
		_cameras.add_child(p)
		_flashes.append(p)


## Cameras going off here and there in a box of seats.
static func flashes(extents: Vector3, amount: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = 1.4
	p.explosiveness = 0.0
	p.randomness = 1.0
	p.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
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
	q.size = Vector2(0.75, 0.75)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(3.2, 3.3, 3.6)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.disable_fog = true
	mat.albedo_texture = _flash_texture()
	q.material = mat
	p.draw_pass_1 = q
	return p


static var _flash_tex: Texture2D

static func _flash_texture() -> Texture2D:
	if _flash_tex == null:
		var g := Gradient.new()
		# a hard spark in a wide glare
		g.offsets = PackedFloat32Array([0.0, 0.10, 0.22, 0.55, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.03), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_flash_tex = t
	return _flash_tex
