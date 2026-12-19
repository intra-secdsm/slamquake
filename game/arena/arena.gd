class_name Arena
extends Node3D
## Everything around ringside: the generated arena (seating, stage, ramp, truss), the
## crowd, the titantron and sweeping house lights. `heat` (0..1) drives the crowd's
## excitement, their noise and how lively the lights are.

var venue: String
var _trim: Array[StandardMaterial3D] = []
var _wash: Array[SpotLight3D] = []
var intensity := 1.0

var crowd: Crowd
var titantron: Titantron
var heat := 0.3:
	set(v):
		heat = clampf(v, 0.0, 1.0)
		if crowd:
			crowd.excitement = heat
var _sweeps: Array[SpotLight3D] = []
var _t := 0.0


func _init(id := "tv") -> void:
	venue = id


func _ready() -> void:
	var suffix := "" if venue == "tv" else "_" + venue
	var scene := load("res://assets/generated/arena%s.glb" % suffix) as PackedScene
	var house := scene.instantiate()
	add_child(house)
	# The angled ring key sits above the lighting truss, so the house would
	# cast a lattice across the canvas. Only the ring and wrestlers cast shadows.
	for mesh in house.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_colour_trim(mesh)
	crowd = Crowd.new()
	crowd.venue = venue
	var a: Dictionary = Ring.spec()["arena"]
	crowd.rows = int(a["venue_rows"].get(venue, a["rows"]))
	if DevTools.has_arg("crowd_rows"):      # performance experiments
		crowd.rows = int(DevTools.get_arg("crowd_rows"))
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


## Imported surfaces are shared by cached scenes. Only animate local overrides.
func _colour_trim(mesh: MeshInstance3D) -> void:
	for i in mesh.mesh.get_surface_count():
		var src := mesh.mesh.surface_get_material(i) as StandardMaterial3D
		if not src or src.resource_name not in ["led_pink", "led_cyan", "neon_pink", "neon_cyan"]:
			continue
		var mat := src.duplicate() as StandardMaterial3D
		var color: Color = Venues.COLORS[venue][0 if src.resource_name.ends_with("pink") else 1]
		mat.albedo_color = color
		mat.emission = color
		mesh.set_surface_override_material(i, mat)
		_trim.append(mat)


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
	var level := 1.0 if Settings.reduce_flashes else intensity
	for mat in _trim:
		mat.emission_energy_multiplier = (4.0 if mat.resource_name.begins_with("neon") else 1.6) * level
	for light in _wash:
		light.light_energy = 6.0 * level
	for i in _sweeps.size():
		_sweeps[i].look_at(_sweep_target(i))
		_sweeps[i].light_energy = (2.0 if venue == "gym" else 5.0) * level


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
