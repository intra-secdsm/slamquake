class_name Arena
extends Node3D
## Everything around ringside: the generated arena (seating, stage, ramp, truss), the
## crowd, the titantron, the lamps with their beams and sweeping house lights. `heat` (0..1)
## drives the crowd's excitement, their noise and how lively the lights are.

## Lights in the building that brighten and dim with the show.
const TRIM: Array[String] = ["led_pink", "led_cyan", "led_gold", "neon_pink", "neon_cyan", "logo_side", "logo_rim", "lens", "bulb"]
const FAN_SPEED := 1.4
## The render layer of the house: the stands, the set, the rig and the fans. The lights over the ring leave it dark
## (ArenaLighting); the floor round the ring is on layer 1 with the ring and the wrestlers.
const HOUSE_LAYER := 2
const GOLD := Color("ffc14a")
const NATURE := ["flame", "water"]

var venue: String
var _trim := {}                        # material: how brightly it glows by itself
var _live := {}                        # LED boards, flames and water: whether it is one that never stands still
var _tints: Array[Array] = []          # [material, parameter, colour] of everything in the venue's colours
var _blades: Array[Node3D] = []
var _overhead: Node3D                  # the rig and the beams over the ring, and the wall behind the match camera
var _picture: ShaderMaterial           # what the monitors show; kept as in Surfaces.dress()
var _wash: Array[SpotLight3D] = []
var intensity := 1.0

var crowd: Crowd
var titantron: Titantron
var lamps: Lamps
var heat := 0.3:
	set(v):
		heat = clampf(v, 0.0, 1.0)
		if crowd:
			crowd.excitement = heat
## 0..1: the neon and the boards turn gold for the winner.
var gold := 0.0:
	set(v):
		if is_equal_approx(v, gold):
			return
		gold = v
		for tint in _tints:
			(tint[0] as ShaderMaterial).set_shader_parameter(tint[1], (tint[2] as Color).lerp(GOLD, gold))
var _sweeps: Array[SpotLight3D] = []
var _t := 0.0                          # the clock of the show, which flashes and sweeps
var _nature := 0.0                     # and the one of fire and water


func _init(id := "tv") -> void:
	venue = id


## The generated model of a venue. Loading it takes a moment: hold on to it to show the venue again.
static func scene(id: String) -> PackedScene:
	return load("res://assets/generated/arena%s.glb" % ("" if id == "tv" else "_" + id))


## The model shown last. On the way from the menu into the ring, and back, the old scene is gone before the new one is
## built: without this the same arena would be loaded again each time.
static var _latest: PackedScene


func _ready() -> void:
	_latest = scene(venue)
	var house := _latest.instantiate()
	add_child(house)
	# The angled ring key sits above the lighting truss, so the house would
	# cast a lattice across the canvas. Only the ring and wrestlers cast shadows.
	for mesh in house.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not mesh.name in ["floor", "monitors"]:
			mesh.layers = HOUSE_LAYER
		if mesh.name.begins_with("fan_blades"):
			_blades.append(mesh)
	_overhead = house.find_child("overhead", true, false)
	_colour(Surfaces.dress(house))
	lamps = Lamps.new(venue)
	add_child(lamps)
	crowd = Crowd.new()
	crowd.venue = venue
	var a: Dictionary = Ring.spec()["arena"]
	crowd.rows = int(a["venue_rows"].get(venue, a["rows"]))
	add_child(crowd)
	titantron = Titantron.new()
	add_child(titantron)
	# the generated screen marks the spot; show the picture on a UV-mapped quad in front of it
	var screen := find_child("titantron_screen", true, false) as MeshInstance3D
	if screen:
		screen.visible = false
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0 * float(a["screen_half_width"]), float(a["screen_top"]) - float(a["screen_bottom"]))
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = titantron.screen_material()
	mi.position = Vector3(0, (float(a["screen_bottom"]) + float(a["screen_top"])) / 2.0, -float(a["stage_back"]) + 0.36)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# the commentators watch the same picture
	var monitors := find_child("monitors", true, false) as MeshInstance3D
	if monitors:
		var picture := ShaderMaterial.new()
		picture.shader = Surfaces.SHADER
		picture.set_shader_parameter("albedo", Color.BLACK)
		picture.set_shader_parameter("roughness", 0.2)
		picture.set_shader_parameter("printed", true)
		picture.set_shader_parameter("picture", titantron.get_texture())
		picture.set_shader_parameter("lit", 1.1)
		monitors.material_override = picture
		_picture = picture
	_build_lights()
	heat = heat


## Point of the stage where wrestlers appear, and the bottom of the ramp (world space).
static func stage_point() -> Vector3:
	var a: Dictionary = Ring.spec()["arena"]
	return Vector3(0, float(a["stage_height"]), -(float(a["stage_front"]) + 1.2))


static func ramp_bottom() -> Vector3:
	var a: Dictionary = Ring.spec()["arena"]
	return Vector3(0, 0, -float(a["ramp_end"]))


## Floor height along the entrance path (stage, ramp, aisle).
static func path_height(z: float) -> float:
	var a: Dictionary = Ring.spec()["arena"]
	var front: float = a["stage_front"]
	var end: float = a["ramp_end"]
	return float(a["stage_height"]) * clampf((-z - end) / (front - end), 0.0, 1.0)


## The venue's two colours go on everything that glows, and on what lights up the drapes.
func _colour(made: Dictionary) -> void:
	var colours: Array = Venues.COLORS[venue]
	for stuff: String in made:
		var mat: ShaderMaterial = made[stuff]
		if stuff.ends_with("_pink") or stuff == "logo_side":
			_tints.append_array([[mat, "emission", colours[0]], [mat, "albedo", colours[0]]])
		elif stuff.ends_with("_cyan"):
			_tints.append_array([[mat, "emission", colours[1]], [mat, "albedo", colours[1]]])
		if stuff in TRIM:
			_trim[mat] = mat.get_shader_parameter("glow")
		if Surfaces.LIVE.has(stuff):
			_tints.append_array([[mat, "colour_a", colours[0]], [mat, "colour_b", colours[1]]])
			_live[mat] = stuff in NATURE
		mat.set_shader_parameter("uplight_left", colours[0])
		mat.set_shader_parameter("uplight_right", colours[1])
	for tint in _tints:
		(tint[0] as ShaderMaterial).set_shader_parameter(tint[1], tint[2])


func _build_lights() -> void:
	var a: Dictionary = Ring.spec()["arena"]
	# stage wash
	for sx in [-1, 1]:
		var l := SpotLight3D.new()
		add_child(l)
		l.look_at_from_position(Vector3(sx * 5.0, 9.0, -8.0), Vector3(0, 1.0, -float(a["stage_front"]) - 1.5))
		l.light_color = Venues.COLORS[venue][0 if sx < 0 else 1]
		_wash.append(l)
		l.light_energy = 6.0
		l.spot_range = 20.0
		l.spot_angle = 28.0
		l.light_volumetric_fog_energy = 0.6
	# house lights sweeping over the crowd
	var cols: Array = Venues.COLORS[venue]
	for i in 4:
		var l := SpotLight3D.new()
		add_child(l)
		l.position = Vector3(0, float(a["truss_height"]) + 1.0, 0)
		l.light_color = cols[i % 2]
		l.light_energy = 5.0
		l.spot_range = 40.0
		l.spot_angle = 9.0
		l.light_volumetric_fog_energy = 1.2
		_sweeps.append(l)


func _process(delta: float) -> void:
	if not Settings.reduce_flashes and venue != "gym":
		_t += delta * (0.4 + heat * 1.2)
	_nature += delta * 0.8
	var level := 1.0 if Settings.reduce_flashes else intensity
	for mat: ShaderMaterial in _trim:
		mat.set_shader_parameter("glow", _trim[mat] * level)
	for mat: ShaderMaterial in _live:
		mat.set_shader_parameter("clock", _nature if _live[mat] else _t)
		mat.set_shader_parameter("level", level)
		mat.set_shader_parameter("heat", heat)
	for blades in _blades:
		if not Settings.reduce_flashes:
			blades.rotate_object_local(Vector3.UP, delta * FAN_SPEED)
	_clear_view(get_viewport().get_camera_3d())
	lamps.clock = _t
	lamps.level = level
	crowd.house = level
	for light in _wash:
		light.light_energy = 6.0 * level
	for i in _sweeps.size():
		_sweeps[i].look_at(_sweep_target(i))
		_sweeps[i].light_energy = (2.0 if venue == "gym" else 5.0) * level


## The hard camera climbs above the rig to look down at the floor behind the ring, among the roof beams and back through
## the wall of a small hall. It looks down so steeply by then that all of it is out of the picture when it goes.
func _clear_view(camera: Camera3D) -> void:
	if _overhead:
		_overhead.visible = camera == null or camera.global_position.y < float(Ring.spec()["arena"]["truss_height"]) - 1.3


## Aim at seated rows on the square bowl. A circular path lights the empty
## floor at the diagonals and misses the upper tiers in deeper venues.
func _sweep_target(i: int) -> Vector3:
	var a: Dictionary = Ring.spec()["arena"]
	var phase := _t * (0.24 + i * 0.04) + (i + 0.25) * TAU / _sweeps.size()
	var row := (crowd.rows - 1) * (0.5 + 0.42 * sin(_t * 1.7 + i))
	var radius := float(a["stands_inner"]) + (row + 0.5) * float(a["row_depth"])
	# Reverse at the entrance cutout instead of sweeping across the screen.
	var limit := PI - atan2(float(a["stage_half_width"]) + 0.65, radius)
	var angle := sin(phase) * limit
	var direction := Vector3(sin(angle), 0, cos(angle))
	var target := direction * (radius / maxf(absf(direction.x), absf(direction.z)))
	target.y = 1.25 + (row + 1.0) * float(a["row_rise"])
	return target
