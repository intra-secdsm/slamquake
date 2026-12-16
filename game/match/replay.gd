class_name Replay
extends Node
## The tape stores poses and presentation cues only. Playback never runs a move,
## applies damage or rewinds the game's clock.

signal done

const SECONDS := 8.0

class Frame:
	var poses: Array = []
	var cues: Array[Callable]
	var props: Array
	var ropes: PackedVector4Array
	var canvas: PackedVector4Array

var match_node: Match
var recording := true
var _tracked: Array[Node3D] = []
var _buf: Array[Frame] = []
var _frame := 0
var _marks := {}
var _pending: Array[Callable] = []
var _stage := ReplayStage.new()
var _playing := false
var _skip := false


func setup(m: Match) -> void:
	match_node = m
	for w in m.wrestlers:
		_tracked.append(w)
	_tracked.append(m.referee)
	_stage.setup(m)
	AudioDirector.cue_played.connect(_record_sound)


func _physics_process(_delta: float) -> void:
	if not recording:
		return
	if not Settings.replays:
		# A gap would mistime both the marks and the cues.
		if not _buf.is_empty() or not _pending.is_empty() or not _marks.is_empty():
			_buf.clear()
			_pending.clear()
			_marks.clear()
		return
	var snap := Frame.new()
	for n in _tracked:
		var ap := _model(n).anim_player
		snap.poses.append([n.global_transform, ap.current_animation, ap.current_animation_position,
			_model(n).pair_pose.contact, _model(n).acting.sample, _fall_sample(n)])
	snap.canvas = match_node.ring.canvas_pose
	snap.ropes = match_node.ring.ropes.capture_pose()
	snap.props = _stage.capture()
	snap.cues = _pending
	_pending = []
	_buf.append(snap)
	if _buf.size() > int(SECONDS * Engine.physics_ticks_per_second):
		_buf.pop_front()
	_frame += 1


func strike(at: Vector3, heavy: bool, blow: Vector3) -> void:
	HitFx.spawn(match_node, at, heavy, blow)
	if recording and Settings.replays:
		_pending.append(HitFx.spawn.bind(self, at, heavy, blow))


func landing(at: Vector3, strength: float, finisher: bool, accent: Color) -> void:
	HitFx.dust(match_node, at, strength, finisher, accent)
	if recording and Settings.replays:
		_pending.append(HitFx.dust.bind(self, at, strength, finisher, accent))


func _record_sound(stream: AudioStream, bus: StringName, at: Vector3, db: float, pitch: float) -> void:
	if recording and Settings.replays:
		_pending.append(_sound.bind(stream, bus, at, db, pitch))


## Dedicated voices let a skip cut the tape without silencing the live crowd.
func _sound(stream: AudioStream, bus: StringName, at: Vector3, db: float, pitch: float) -> void:
	var voice
	if bus == &"Crowd":
		voice = AudioStreamPlayer.new()
	else:
		voice = AudioStreamPlayer3D.new()
		voice.unit_size = 8.0
		voice.max_db = -1.0
	add_child(voice)
	if voice is AudioStreamPlayer3D:
		voice.global_position = at
	voice.bus = bus
	voice.stream = stream
	voice.volume_db = db - 2.0
	voice.pitch_scale = pitch
	voice.finished.connect(voice.queue_free)
	voice.play()


func mark(mark_name: String) -> void:
	if recording and Settings.replays:
		_marks[mark_name] = _frame


func frames_since(mark_name: String) -> int:
	if not _marks.has(mark_name):
		return -1
	var ago := _frame - int(_marks[mark_name])
	return ago if ago <= _buf.size() else -1


func has_runup(ago: int, seconds: float) -> bool:
	return ago > 0 and _buf.size() - ago >= seconds * Engine.physics_ticks_per_second


func _input(event: InputEvent) -> void:
	if _playing and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		InputRouter.swallow_held()
		_skip = true


func highlight(ago: int, before: float, after: float, subjects: Array, title: String, pin: bool) -> void:
	var hz := Engine.physics_ticks_per_second
	var start := mini(_buf.size(), ago + roundi(before * hz))
	await play(start, start - ago + roundi(after * hz), subjects, ago, title, pin)


## Time here is relative to contact in recorded seconds.
func _speed(seconds: float, pin: bool) -> float:
	return lerpf(0.5 if pin else 0.28, 0.92, smoothstep(0.07, 0.42, absf(seconds)))


func play(start_ago: int, length: int, subjects: Array, impact_ago := -1, title := "", pin := false) -> void:
	if _playing or _buf.size() < 2 or start_ago < 2 or length <= 0:
		return
	recording = false
	_playing = true
	_skip = false
	var m := match_node
	var first := maxi(0, _buf.size() - start_ago)
	var last := mini(_buf.size() - 1, first + length)
	var impact := _buf.size() - impact_ago if impact_ago >= 0 else -1
	var saved := []
	for n in _tracked:
		var ap := _model(n).anim_player
		saved.append([n.global_transform, ap.current_animation, ap.current_animation_position,
			ap.speed_scale, n.is_physics_processing(), _model(n).pair_pose.contact, _model(n).acting.sample, _fall_sample(n)])
		n.set_physics_process(false)
		ap.speed_scale = 0.0
	var ropes := m.ring.ropes
	var live_canvas := m.ring.canvas_pose
	var flexing := m.ring.is_physics_processing()
	m.ring.set_physics_process(false)
	var live_ropes := ropes.capture_pose()
	var moving := ropes.is_physics_processing()
	ropes.set_physics_process(false)
	_stage.begin(self)
	var live_camera := get_viewport().get_camera_3d()
	var following := m.camera.is_processing()
	m.camera.set_process(false)
	var hud_visible := m.hud.visible
	m.hud.hide()

	await _run_clip(first, last, impact, subjects, title, pin)

	_stage.restore()
	m.ring.show_canvas(live_canvas)
	m.ring.set_physics_process(flexing)
	ropes.show_pose(live_ropes)
	ropes.set_physics_process(moving)
	for i in _tracked.size():
		var n := _tracked[i]
		_model(n).pair_pose.contact = saved[i][5]
		_model(n).show_acting(saved[i][6])
		if _model(n).contact_fall:
			_model(n).contact_fall.sample = saved[i][7]
		n.global_transform = saved[i][0]
		var ap := _model(n).anim_player
		if saved[i][1] != "":
			ap.play(saved[i][1], 0.0)
			ap.seek(saved[i][2], true)
		else:
			ap.stop()
		ap.speed_scale = saved[i][3]
		n.set_physics_process(saved[i][4])
	for child in get_children():
		if child is AudioStreamPlayer or child is AudioStreamPlayer3D:
			child.stop()
		child.queue_free()
	if live_camera:
		live_camera.make_current()
	m.camera.set_process(following)
	m.hud.visible = hud_visible
	_playing = false
	done.emit()


func _run_clip(first: int, last: int, impact: int, subjects: Array, title: String, pin: bool) -> void:
	var camera := ReplayCamera.new()
	add_child(camera)
	camera.make_current()
	if impact > first and not subjects.is_empty():
		# Choose the angle from the actual hold, even if the run-up starts facing away.
		var contact := _buf[impact - 1].poses
		var attacker: Transform3D = contact[_tracked.find(subjects[0])][0]
		var referee: Transform3D = contact.back()[0]
		camera.choose_side(attacker, referee, pin)
	var overlay := ReplayOverlay.new()
	add_child(overlay)
	overlay.setup(title, float(impact - first) / (last - first))

	var hz := float(Engine.physics_ticks_per_second)
	var t := float(first)
	var next_cue := first
	var elapsed := 0.0
	while is_inside_tree() and not _skip:
		# On three, the final bell immediately replaces the cover with victory
		# clips. Hold the last cover pose while the slap and crowd play out.
		_apply(minf(t, impact - 1) if pin and impact > first else t)
		# Play once on crossing the frame, even when a render spans several ticks.
		while next_cue <= int(t):
			for cue in _buf[next_cue].cues:
				cue.call()
			next_cue += 1
		var speed := _speed((t - impact) / hz, pin) if impact >= 0 else 0.5
		for child in get_children():
			if child is HitFx:
				child.set_playback_speed(speed)
		var progress := (t - first) / (last - first)
		camera.frame(subjects, pin, progress, get_process_delta_time())
		overlay.update_tape(progress, speed, elapsed, (last - t) / hz / speed)
		await get_tree().process_frame
		if t >= last:
			break
		var dt := get_process_delta_time()
		elapsed += dt
		t = minf(last, t + dt * hz * speed)


func _apply(t: float) -> void:
	var i := int(t)
	var k := t - i
	var a := _buf[i].poses
	var b := _buf[mini(i + 1, _buf.size() - 1)].poses
	match_node.ring.show_canvas(_buf[i].canvas)
	match_node.ring.ropes.show_pose(_buf[i].ropes)
	_stage.show_frame(_buf[i].props)
	for j in _tracked.size():
		var n := _tracked[j]
		_model(n).pair_pose.contact = a[j][3]
		# A clip change can rebase a root bone onto the actor in one tick.
		var blend := k if a[j][1] == b[j][1] else 0.0
		if _model(n).contact_fall:
			var fall: ContactFall.Sample = a[j][5]
			_model(n).contact_fall.sample = fall.blend(b[j][5], blend) if fall else null
		var pose: WrestlerActing.Sample = a[j][4]
		_model(n).show_acting(pose.blend(b[j][4], blend))
		n.global_transform = (a[j][0] as Transform3D).interpolate_with(b[j][0], blend)
		var ap := _model(n).anim_player
		var anim: String = a[j][1]
		if anim == "":
			continue
		if ap.current_animation != anim:
			ap.play(anim, 0.0)
		var pos := lerpf(a[j][2], b[j][2], k) if b[j][1] == anim and b[j][2] >= a[j][2] else float(a[j][2])
		ap.seek(pos, true)


func _model(n: Node3D) -> WrestlerModel:
	return n.model if n is Wrestler else (n as Referee).model


func _fall_sample(n: Node3D) -> ContactFall.Sample:
	var fall := _model(n).contact_fall
	return fall.sample if fall else null
