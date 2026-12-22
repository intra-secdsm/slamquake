class_name ArenaLighting
extends Node3D
## Arena look: dark house, bright ring, coloured 90s rim lights, haze for light beams.

const RIM_ENERGY := 9.0
const KEY_ENERGY := 14.0
const HOUSE_LIGHT := preload("res://arena/house_light.gdshader")

@export var haze_density: float = 0.004

var venue: String
var _key: SpotLight3D
var _kick: SpotLight3D
var _rims: Array[SpotLight3D] = []
var _burst := 0.0
var _gold := 0.0


func _init(id := "tv") -> void:
	venue = id


func _ready() -> void:
	var colors: Array = Venues.COLORS[venue]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.012, 0.03)
	# The hall as gloss and shade see it: lamps overhead, the canvas below, colour behind.
	var hall := ShaderMaterial.new()
	hall.shader = HOUSE_LIGHT
	hall.set_shader_parameter("stage_color", colors[0])
	hall.set_shader_parameter("rim_color", colors[1])
	hall.set_shader_parameter("house_color", colors[2])
	hall.set_shader_parameter("house", 2.0 if venue == "gym" else 1.0)
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky.sky_material = hall
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ambient_light_energy = 0.42
	if venue == "gym":
		env.ambient_light_energy = 0.6
		haze_density = 0.001
	elif venue == "beach":
		env.background_mode = Environment.BG_SKY
		var sunset := ShaderMaterial.new()
		sunset.shader = preload("res://arena/sunset.gdshader")
		env.sky.sky_material = sunset
		env.ambient_light_energy = 0.42
		haze_density = 0.0008
		var sun := DirectionalLight3D.new()
		add_child(sun)
		sun.look_at(Vector3(-0.57, -0.17, 1.0))
		sun.light_color = Color("ff9e57")
		sun.light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.55
	env.tonemap_agx_contrast = 1.42
	env.glow_enabled = true
	env.glow_intensity = 0.27
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 2.0
	env.ssao_enabled = true
	env.ssao_radius = 0.32
	env.ssao_intensity = 2.1
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = haze_density
	env.volumetric_fog_albedo = Color(0.8, 0.8, 0.9)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.16
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# The key hangs in front of the ring and to one side, so that faces, chests and arms all have a lit
	# side and a shaded one. It covers the far corners of the ring too.
	var focus := Vector3(0, 1.2, 0)
	_key = _spot(Vector3(-5.2, 9.6, 5.6), focus, Color(1.0, 0.945, 0.87), KEY_ENERGY, 37.0, true)
	_key.shadow_blur = 1.4
	_key.light_specular = 0.8
	# Its opposite number behind the ring lights hair, shoulders and the edge of every muscle.
	_kick = _spot(Vector3(5.6, 9.2, -5.4), focus, Color(0.86, 0.92, 1.0), KEY_ENERGY * 0.62, 37.0, true)
	_kick.shadow_blur = 1.4
	# A weak lamp by the camera keeps the eyes alive. It has no highlight of its own.
	_spot(Vector3(2.5, 4.0, 11), focus, Color(1.0, 0.94, 0.88), 0.9, 29.0, false).light_specular = 0.15
	# Keep the venue colours on the silhouette as the crowd heats up.
	for i in 2:
		var x := 9.0 if i == 0 else -9.0
		_rims.append(_spot(Vector3(x, 5, -7), Vector3(0, 1.8, 0), colors[i], RIM_ENERGY, 24.0, false))
	_apply_quality(env)
	Settings.changed.connect(_apply_quality.bind(env))


func _spot(pos: Vector3, target: Vector3, color: Color, energy: float, angle: float, shadow: bool) -> SpotLight3D:
	var l := SpotLight3D.new()
	add_child(l)
	l.look_at_from_position(pos, target)
	l.light_color = color
	l.light_energy = energy
	l.spot_range = 30.0
	l.spot_angle = angle
	l.spot_attenuation = 0.6
	l.shadow_enabled = shadow
	l.light_volumetric_fog_energy = 0.35
	return l


## Low graphics quality drops the two costliest effects: the volumetric haze and SSAO.
func _apply_quality(env: Environment) -> void:
	env.ssao_enabled = Settings.high_quality
	env.volumetric_fog_enabled = Settings.high_quality
	if _kick:
		_kick.shadow_enabled = Settings.high_quality


## A kickout lifts the house lights, then eases back into the crowd's normal energy.
func near_fall() -> void:
	_burst = 1.0


func direct(arena: Arena, delta: float, entrance: bool, suspense: bool, victory: bool) -> void:
	var level := 1.0 + (arena.heat - 0.3) * 0.68
	var key := KEY_ENERGY
	if entrance:
		level = 1.65
		key = 7.0
	elif victory:
		level = 1.85
	elif suspense:
		level = 0.48
	else:
		level += _burst * 0.92
	_burst = move_toward(_burst, 0.0, delta * 0.7)
	var blend := 1.0 - exp(-delta * 4.5)
	if Settings.reduce_flashes:
		level = 1.0
		key = KEY_ENERGY
		blend = 1.0
	arena.intensity = lerpf(arena.intensity, level, blend)
	_key.light_energy = lerpf(_key.light_energy, key, blend)
	_kick.light_energy = _key.light_energy * 0.62
	arena.crowd.spill = _key.light_energy / KEY_ENERGY
	_gold = lerpf(_gold, 1.0 if victory and not Settings.reduce_flashes else 0.0, blend)
	for i in _rims.size():
		var base: Color = Venues.COLORS[venue][i]
		_rims[i].light_color = base.lerp(Color("ffd479"), _gold)
		_rims[i].light_energy = RIM_ENERGY * arena.intensity
