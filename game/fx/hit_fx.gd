class_name HitFx
extends Node3D
## Shared meshes and materials avoid a shader compilation hitch on every new contact.
## Only the emitter and the short-lived animation belong to each hit.

static var _dust_mesh: QuadMesh
static var _dust_curve: Curve
static var _dust_fade: Gradient
static var _spray_mesh: SphereMesh
static var _spray_fade: Gradient
static var _sparks: QuadMesh
static var _wave: PlaneMesh

var _animations: Array[Tween] = []


## A replay has its own clock. Stretch the spray, glow and shader curves together.
func set_playback_speed(speed: float) -> void:
	for animation in _animations:
		if animation.is_valid():
			animation.set_speed_scale(speed)
	for child in get_children():
		if child is CPUParticles3D:
			child.speed_scale = speed


func _tween() -> Tween:
	var animation := create_tween()
	_animations.append(animation)
	return animation


func _init() -> void:
	# Match itself processes pause-menu input even when the fight is frozen.
	process_mode = Node.PROCESS_MODE_PAUSABLE


static func spawn(parent: Node, at: Vector3, heavy: bool, blow := Vector3.ZERO) -> HitFx:
	_make_shared()
	var fx := HitFx.new()
	parent.add_child(fx)
	fx.global_position = at
	fx._sweat(heavy, blow)
	fx._burst(blow, 1.0 if heavy else 0.64)
	fx._tween().tween_callback(fx.queue_free).set_delay(0.6)
	return fx


## Compile the particle and impact materials before the first hit. Keep the warm-up
## inside a pixel and leave the lights off, even when the camera is moving.
static func prewarm(camera: Camera3D) -> void:
	var at := camera.to_global(Vector3(0, 0, -1.5))
	# Pass a canvas-level point to warm the wave even in a low camera shot.
	for fx: HitFx in [spawn(camera, at, true), dust(camera, Vector3.UP * Ring.canvas_height(), 1.0, true)]:
		fx.global_position = at
		fx.scale = Vector3.ONE * 0.001
		for child in fx.get_children():
			if child is Light3D:
				child.visible = false
			if child is CPUParticles3D:
				child.local_coords = true
				# Billboard particles discard the parent scale. Shrink only the
				# warm-up quad so the first live frames never get a dust cloud.
				if child.mesh == _dust_mesh:
					var tiny := QuadMesh.new()
					tiny.material = _dust_mesh.material
					tiny.size = _dust_mesh.size * 0.001
					child.mesh = tiny


static func dust(parent: Node, at: Vector3, strength := 1.0, finisher := false,
		accent := Color("00e5ff")) -> HitFx:
	_make_shared()
	var fx := HitFx.new()
	parent.add_child(fx)
	fx.global_position = at + Vector3.UP * 0.035
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.explosiveness = 0.94
	puff.amount = roundi(22 * strength)
	puff.lifetime = 0.57
	puff.direction = Vector3.UP
	puff.spread = 84.0
	puff.flatness = 0.8
	puff.initial_velocity_min = 0.85
	puff.initial_velocity_max = 2.1 * strength
	puff.gravity = Vector3(0, -1.6, 0)
	puff.damping_min = 2.0
	puff.damping_max = 3.0
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	puff.emission_ring_axis = Vector3.UP
	puff.emission_ring_radius = 0.44
	puff.emission_ring_inner_radius = 0.24
	puff.emission_ring_height = 0.02
	puff.scale_amount_min = 0.65
	puff.scale_amount_max = 1.3
	puff.scale_amount_curve = _dust_curve
	puff.color_ramp = _dust_fade
	puff.mesh = _dust_mesh
	fx.add_child(puff)
	puff.emitting = true
	if finisher and not Settings.reduce_flashes and is_equal_approx(at.y, Ring.canvas_height()):
		var wave := fx._animate("Shockwave", _wave, 0.44)
		wave.set_instance_shader_parameter("half_width", Ring.canvas_half())
		wave.set_instance_shader_parameter("accent", accent)
	if finisher or strength >= 1.2:
		fx._burst(Vector3.ZERO, 1.65 if finisher else 0.78, 0.2)
	fx._tween().tween_callback(fx.queue_free).set_delay(0.75)
	return fx


func _animate(label: String, shape: Mesh, duration: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = shape
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var tw := _tween()
	tw.tween_method(func(t: float) -> void: node.set_instance_shader_parameter("progress", t), 0.0, 1.0, duration)
	tw.tween_callback(node.hide)
	return node


func _burst(blow: Vector3, power: float, lift := 0.0) -> void:
	if Settings.reduce_flashes:
		return
	var sparks := _animate("Sparks", _sparks, 0.13 + 0.06 * power)
	if not blow.is_zero_approx():
		sparks.rotation.y = atan2(-blow.z, blow.x)
	else:
		sparks.set_instance_shader_parameter("directional", 0.0)
	sparks.set_instance_shader_parameter("power", power)
	sparks.position.y = lift
	var flash := OmniLight3D.new()
	flash.light_color = Color(1.0, 0.79, 0.52)
	flash.light_energy = 4.0 * power
	flash.omni_range = 2.5
	add_child(flash)
	_tween().tween_property(flash, "light_energy", 0.0, 0.12)


func _sweat(heavy: bool, blow: Vector3) -> void:
	var spray := CPUParticles3D.new()
	spray.one_shot = true
	spray.explosiveness = 1.0
	spray.amount = 34 if heavy else 14
	spray.lifetime = 0.47
	spray.direction = (blow + Vector3.UP * 0.72).normalized()
	spray.spread = 82.0 if blow.is_zero_approx() else 45.0
	spray.initial_velocity_min = 1.7
	spray.initial_velocity_max = 5.2 if heavy else 3.6
	spray.gravity = Vector3(0, -9.8, 0)
	spray.scale_amount_min = 0.45
	spray.scale_amount_max = 1.05
	spray.color_ramp = _spray_fade
	spray.mesh = _spray_mesh
	add_child(spray)
	spray.emitting = true


static func _make_shared() -> void:
	if _dust_mesh:
		return
	_sparks = QuadMesh.new()
	_sparks.size = Vector2(1.65, 1.65)
	var sparks_mat := ShaderMaterial.new()
	sparks_mat.shader = preload("res://fx/impact.gdshader")
	_sparks.material = sparks_mat
	_wave = PlaneMesh.new()
	_wave.size = Vector2(4.4, 4.4)
	var wave_mat := ShaderMaterial.new()
	wave_mat.shader = preload("res://fx/shockwave.gdshader")
	_wave.material = wave_mat

	_dust_curve = Curve.new()
	_dust_curve.add_point(Vector2(0, 0.35))
	_dust_curve.add_point(Vector2(0.48, 1.0))
	_dust_curve.add_point(Vector2(1, 1.35))
	_dust_fade = Gradient.new()
	_dust_fade.colors = PackedColorArray([Color(1, 0.94, 0.86, 0.44), Color(0.8, 0.88, 1, 0)])
	_dust_mesh = QuadMesh.new()
	_dust_mesh.size = Vector2(0.56, 0.28)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = Crowd._flash_texture()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_dust_mesh.material = mat

	_spray_fade = Gradient.new()
	_spray_fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(0.5, 0.82, 1, 0)])
	_spray_fade.add_point(0.48, Color(0.8, 0.95, 1, 0.9))
	_spray_mesh = SphereMesh.new()
	_spray_mesh.radius = 0.014
	_spray_mesh.height = 0.028
	_spray_mesh.radial_segments = 6
	_spray_mesh.rings = 3
	mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spray_mesh.material = mat
