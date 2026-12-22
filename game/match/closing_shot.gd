class_name ClosingShot
extends Node3D
## A centre-ring portrait after the replay. Stand-ins let both partners take
## their marks even if one finished outside or was still climbing the ropes.

# The first sustained chord of title_theme() starts 1.5 beats into the fanfare.
const REVEAL := 1.5 * 60.0 / 126.0
static var _foil: QuadMesh

var portraits: Array[WrestlerModel] = []
var _camera := Camera3D.new()
var _height := 0.0


func present(m: Match, win: Wrestler, title: String, accent: Color, motif: String) -> void:
	m.hud.show_bars(false)
	m.hud.set_process_unhandled_input(false)
	m.hud.banner("", 0.0)
	m.camera.set_process(false)
	for w in m.wrestlers:
		w.hide()
	m.referee.hide()
	position.y = Ring.canvas_height()
	var team: Array[Wrestler] = [win]
	if win.teammate:
		team.append(win.teammate)
	for i in team.size():
		var w := team[i]
		var hero := WrestlerModel.new()
		hero.look = w.model.look
		add_child(hero)
		hero.acting.inherit_condition(w.model.acting)
		portraits.append(hero)
		_height = maxf(_height, w.model_scale())
		var side := i * 2 - 1 if team.size() == 2 else 0
		hero.position.x = side * 0.99
		hero.rotation.y = -side * 0.16
		hero.play("victory_" + w.motion_id, 0.0)
		hero.anim_player.advance(0.0)

	add_child(_camera)
	_camera.make_current()
	_frame(0.0)
	var push := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	push.tween_method(_frame, 0.0, 1.0, 2.85)
	var headline := "WINNERS" if team.size() == 2 else "WINNER"
	# Keep the championship result under wraps until the musical accent.
	m.arena.titantron.show_text("", "", accent, accent.lerp(Color.WHITE, 0.4), motif)
	var result := title
	if title.is_empty():
		result = headline
		if m.finish_reason != "DISQUALIFIED":
			result += "  /  " + m.finish_reason
		else:
			result += "  /  BY DISQUALIFICATION"
	var cue := create_tween()
	cue.tween_interval(REVEAL)
	cue.tween_callback(func():
		for i in portraits.size():
			portraits[i].set_belt(team[i].model.belt_kind())
		m.arena.titantron.show_text(m.team_name(win), title if title != "" else headline,
			accent, accent.lerp(Color.WHITE, 0.4), motif)
		m.hud.name_card(m.team_name(win), result, accent, not title.is_empty())
		m.arena.crowd.pop(1.0)
		_confetti(accent, not title.is_empty())
	)
	cue.tween_interval(2.0)
	cue.tween_callback(m.hud.hide_name_card)


func _frame(t: float) -> void:
	var tag := portraits.size() == 2
	var yaw := lerpf(-0.08, 0.06, t) if tag else lerpf(-0.28, 0.12, t)
	var radius := lerpf(2.95, 2.70 if tag else 2.32, t)
	var eye := Vector3(sin(yaw) * radius, _height * lerpf(1.30, 1.10, t), cos(yaw) * radius)
	var half_height := _height * lerpf(1.50, 1.32 if tag else 1.08, t)
	if tag:
		# The partners stand two metres apart regardless of a custom wrestler's height.
		half_height = maxf(half_height, 1.30)
	_camera.fov = rad_to_deg(2 * atan(half_height / radius))
	_camera.look_at_from_position(to_global(eye), to_global(Vector3.UP * _height * lerpf(1.2, 1.42, t)))


## One piece of confetti. Shared, so that its shader is compiled once.
static func foil() -> QuadMesh:
	if _foil == null:
		_foil = QuadMesh.new()
		_foil.size = Vector2(0.035, 0.075)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_foil.material = mat
	return _foil


func _confetti(accent: Color, champion: bool) -> void:
	for side in [-1, 1]:
		var burst := CPUParticles3D.new()
		burst.mesh = foil()
		burst.amount = 100 if Settings.high_quality else 36
		burst.one_shot = true
		burst.lifetime = 3.0
		burst.explosiveness = 0.92
		burst.position = Vector3(side * 2.2, 0.2, -0.85)
		burst.direction = Vector3(-side * 0.38, 1.0, 0.0)
		burst.spread = 22.0
		burst.initial_velocity_min = 4.6
		burst.initial_velocity_max = 6.2
		burst.gravity = Vector3.DOWN * 4.5
		burst.angle_min = -180.0
		burst.angle_max = 180.0
		burst.particle_flag_rotate_y = true
		burst.angular_velocity_min = -480.0
		burst.angular_velocity_max = 480.0
		burst.color_initial_ramp = Gradient.new()
		burst.color_initial_ramp.colors = PackedColorArray([accent, accent.lightened(0.45)])
		if champion:
			burst.color_initial_ramp.add_point(0.4, Color("ffba26"))
			burst.color_initial_ramp.add_point(0.8, Color("ffe18a"))
		add_child(burst)
		burst.finished.connect(burst.queue_free)
