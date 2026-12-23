class_name MenuStage
extends Node3D
## Live backdrop for the front end: the arena with its crowd, and the selected wrestlers
## standing in the ring (right of the menu), with a slowly drifting camera.
## Create-a-wrestler uses preview(): one wrestler on a slow turntable, framed close, or
## ("stage") posing on the entrance stage under their titantron with their pyro going off.
## Career story scenes use promo(): the cast face each other mid-ring, the camera on the speaker.

const BOARD_CENTER := 420.0

var _models: Array[WrestlerModel] = []
var _lineup := 0      # how many of them the current lineup uses; the rest stay hidden
var _cam: Camera3D
var _card_distance := 0.0
var _card_aim := 1.08
var _t := 0.0
var arena: Arena
## Set this before the stage joins the tree to put everything in step by step, with light(), open(), put_up_ring() and
## hire(). As long as it is set the camera looks into the void: nothing that the graphics driver is still compiling may be
## in the picture, or the picture stops until it's ready.
var in_steps := false
var _lighting: ArenaLighting
var preview_venue := false
var _venues := {}                # the models of the arenas shown so far, so that browsing doesn't stutter
# create-a-wrestler preview
var _pivot: Node3D
var _hero: WrestlerModel
var _stooge: WrestlerModel       # stand-in opponent for paired moves
var _focus := ""                 # "" = lineup, "full", "head", "stage" or "promo"
var _speaker := -1               # promo: who's talking (-1 = narration, a wide shot)
var _spin := 0.0
var _move := ["", ""]
var _move_wait := 0.0
var _pyro := ""                  # stage preview: pyro style on a loop
var _pyro_color := Color.WHITE
var _pyro_wait := 0.0
var _pyro_id := 0                # instance id of the pyro going off now


func _ready() -> void:
	_cam = Camera3D.new()
	_cam.fov = 45
	add_child(_cam)
	_cam.current = true
	if not in_steps:
		light("tv")
		open("tv")
		put_up_ring()


## Everything is in place: the camera comes back from the void. Views that it would glide to begin where they end.
func reveal() -> void:
	in_steps = false
	_process(0.2)


## Keep the lineup and ring in place while the player browses venues.
func set_venue(id: String) -> void:
	if arena:
		if arena.venue == id:
			return
		arena.free()
		_lighting.free()
	light(id)
	open(id)


func light(id: String) -> void:
	_lighting = ArenaLighting.new(id)
	add_child(_lighting)


func open(id: String) -> void:
	_venues[id] = Arena.scene(id)
	arena = Arena.new(id)
	add_child(arena)
	arena.heat = 0.45
	_show_logo()


func _show_logo() -> void:
	var colors: Array = Venues.COLORS[arena.venue]
	var subtitle: String = "SUPLEX SPECTACULAR!" if arena.venue == "tv" else Venues.NAMES[arena.venue].to_upper()
	arena.titantron.show_text("SLAMQUAKE!", subtitle, colors[0], colors[1])


## Put these looks in the ring, facing the camera (up to four); belts: a championship belt
## each (WrestlerModel.set_belt), if given. Pass roster entries for signature stances.
func show_lineup(looks: Array, belts: Array = [], entries: Array = []) -> void:
	end_preview()
	_lineup = looks.size()
	var y := Ring.canvas_height()
	while _models.size() < looks.size():
		hire()
	for i in _models.size():
		var m := _models[i]
		m.visible = i < looks.size()
		if not m.visible:
			continue
		m.look = looks[i]
		var stance := "idle" if entries.is_empty() else "idle_" + Wrestler.motion_for(entries[i])
		if m.anim_player.current_animation != stance:
			m.play(stance, 0.12)
		var n := looks.size()
		m.position = Vector3(0.2 + (i - (n - 1) * 0.5) * 1.15, y, 0.6 - absf(i - (n - 1) * 0.5) * 0.35)
		m.rotation.y = 0.25 - i * 0.12
		m.set_belt(belts[i] if i < belts.size() else 0)


func put_up_ring() -> void:
	add_child(Ring.new())


## One more body for the lineup.
func hire() -> void:
	var m := WrestlerModel.new()
	add_child(m)
	m.play("idle", 0.0)
	m.anim_player.seek(randf() * 2.0, true)
	_models.append(m)


## Place the two sides above their nameplates. Keep the lens inside the
## ropes and move the lineup back for four wrestlers.
func match_card(entries: Array, belts: Array = [], result := false) -> void:
	var looks := entries.map(func(e: Dictionary) -> WrestlerLook: return e.look)
	show_lineup(looks, belts, entries)
	_focus = "card"
	var tag := looks.size() == 4
	_card_distance = 5.13 if tag else 3.83
	_card_aim = 1.0 if tag else 1.08      # two stand closer; this keeps the title on the big screen in the picture
	for i in looks.size():
		var m := _models[i]
		var slot := float(i) - (looks.size() - 1) * 0.5
		m.position.x = slot * (0.93 if tag else 1.37)
		m.position.z = 2.88 - _card_distance
		# Face the lens, then turn the two sides slightly towards each other.
		m.rotation.y = atan2(-m.position.x, _card_distance)
		if not result:
			m.rotation.y -= signf(slot) * 0.39


## A story scene: up to three wrestlers face each other mid-ring; speaker is the one talking
## (-1 for narration). The camera favours whoever has the floor.
func promo(looks: Array, belts: Array, speaker: int) -> void:
	show_lineup(looks, belts)
	_focus = "promo"
	_speaker = speaker
	var y := Ring.canvas_height()
	var n := looks.size()
	var spots: Array = [[Vector3.ZERO], [Vector3(-0.6, 0, 0), Vector3(0.6, 0, 0)],
		[Vector3(-0.7, 0, 0.1), Vector3(0.7, 0, 0.1), Vector3(0, 0, -0.65)]][clampi(n, 1, 3) - 1]
	for i in mini(n, 3):
		var m := _models[i]
		m.position = spots[i] + Vector3(0, y, 0)
		m.rotation.y = atan2(-m.position.x, -m.position.z + 0.15) if n > 1 else 0.3


## One wrestler alone for editing; focus "full" or "head" frames the camera in the ring,
## "stage" puts them on the entrance stage (see preview_entrance).
func preview(look: WrestlerLook, focus: String = "full") -> void:
	for m in _models:
		m.visible = false
	if _pivot == null:
		_pivot = Node3D.new()
		add_child(_pivot)
		_pivot.position = Vector3(0.1, Ring.canvas_height(), 0.5)
		_hero = WrestlerModel.new()
		_pivot.add_child(_hero)
		_hero.play("idle", 0.0)
		_stooge = WrestlerModel.new()
		var plain := WrestlerLook.new()
		plain.trunks_color = Color(0.35, 0.35, 0.4)
		plain.trim_color = Color(0.5, 0.5, 0.55)
		plain.pads_color = Color(0.35, 0.35, 0.4)
		plain.hair_style = "bald"
		_stooge.look = plain
		_pivot.add_child(_stooge)
		_stooge.visible = false
	_pivot.visible = true
	_hero.look = look
	_hero.apply_look()
	if _focus == "stage" and focus != "stage":
		_leave_stage()
	_focus = focus
	_pivot.position = Arena.stage_point() if focus == "stage" else Vector3(0.1, Ring.canvas_height(), 0.5)


## The titantron and pyro for the wrestler on the stage; the pyro goes off again whenever
## its style or colour changes, and on a loop while the preview lasts.
func preview_entrance(title: String, subtitle: String, color: Color, motif: String, pyro: String) -> void:
	arena.titantron.show_text(title, subtitle, color, color.lerp(Color.WHITE, 0.4), motif)
	if pyro != _pyro or color != _pyro_color:
		_pyro = pyro
		_pyro_color = color
		_fire_pyro()


func focus() -> String:
	return _focus


func _fire_pyro() -> void:
	var old := instance_from_id(_pyro_id) as Node
	if old and not old.is_queued_for_deletion():
		old.queue_free()
	_pyro_wait = 0.0
	_pyro_id = Pyro.fire(self, Arena.stage_point() + Vector3(0, 0, 1.0), _pyro_color, _pyro).get_instance_id()


func _leave_stage() -> void:
	_pyro = ""
	var old := instance_from_id(_pyro_id) as Node
	if old and not old.is_queued_for_deletion():
		old.queue_free()
	_show_logo()


## Show a move on the preview wrestler (paired moves get the stand-in opponent); "" = idle.
func preview_move(anim_a: String, anim_d: String = "") -> void:
	if _hero == null:
		return
	_move = [anim_a, anim_d]
	_move_wait = 0.0
	_start_move()


func end_preview() -> void:
	if _focus == "stage":
		_leave_stage()
	_focus = ""
	if _pivot:
		_pivot.visible = false
	# back to the lineup as it was: models left over from a bigger lineup stay hidden
	for i in _models.size():
		_models[i].visible = i < _lineup


func _start_move() -> void:
	var a: String = _move[0]
	if a == "" or not _hero.has_animation(a):
		_stooge.visible = false
		_hero.play("idle", 0.2)
		return
	_hero.play(a, 0.1)
	_hero.anim_player.seek(0.0, true)
	var d: String = _move[1]
	_stooge.visible = d != "" and _stooge.has_animation(d)
	if _stooge.visible:
		_stooge.play(d, 0.0)
		_stooge.anim_player.seek(0.0, true)


func _process(delta: float) -> void:
	if in_steps:
		_cam.look_at_from_position(Vector3.DOWN * 500.0, Vector3(0, -500, -10))
		return
	_t += delta
	var y := Ring.canvas_height()
	if _focus == "card":
		# Shift the image instead of yawing the camera. Both teams stay
		# the same size and the screen behind them stays centred.
		var view := 2.0 * _cam.near * tan(deg_to_rad(22.5))
		var height := view * get_viewport().get_visible_rect().size.y / 1080.0
		if _cam.projection != Camera3D.PROJECTION_FRUSTUM or not is_equal_approx(_cam.size, height):
			_cam.set_frustum(height, Vector2(-BOARD_CENTER * view / 1080.0, 0), _cam.near, _cam.far)
		if preview_venue:
			_cam.look_at_from_position(Vector3(2.8, 4.6, 10.5), Vector3(0, 3.9, -2))
			return
		var eye := Vector3(0, y + 1.75, 2.88)
		_cam.look_at_from_position(eye, Vector3(0, y + _card_aim, 2.88 - _card_distance))
		return
	if _cam.projection == Camera3D.PROJECTION_FRUSTUM:
		_cam.set_perspective(45, _cam.near, _cam.far)
	if _focus == "promo":
		_promo_view(delta)
		return
	if _focus == "":
		var swing := sin(_t * 0.12) * 0.6
		_cam.look_at_from_position(Vector3(-2.6 + swing, y + 1.7, 5.6), Vector3(-1.4 + swing * 0.5, y + 1.15, 0.0))
		return
	if _focus == "stage":
		_stage_view(delta)
		return
	# moves play facing the camera at a three-quarter angle; otherwise the wrestler turns slowly
	if _move[0] != "":
		_pivot.rotation.y = lerp_angle(_pivot.rotation.y, -0.7, delta * 4.0)
		_loop_move(delta)
	else:
		_spin += delta * 0.45
		_pivot.rotation.y = sin(_spin) * 0.9
	var p := _pivot.position
	var eye := Vector3(p.x - 1.75, y + 1.45, p.z + 3.9)
	var at := Vector3(p.x - 0.95, y + 0.95, p.z)
	if _focus == "head":
		eye = Vector3(p.x - 0.42, y + 1.78, p.z + 1.25)
		at = Vector3(p.x - 0.22, y + 1.66, p.z)
	_ease_camera(eye, at, delta)


## Over the listener's shoulder onto the speaker; narration gets a wide two-shot.
func _promo_view(delta: float) -> void:
	var y := Ring.canvas_height()
	var shown := _models.filter(func(m: WrestlerModel) -> bool: return m.visible)
	var centre := Vector3(0, y, 0)
	if _speaker < 0 or _speaker >= shown.size() or shown.size() == 1:
		var who: WrestlerModel = shown[maxi(_speaker, 0)] if shown.size() == 1 else null
		var at := (who.position if who else centre) + Vector3(0, 1.35, 0)
		_ease_camera(at + Vector3(-0.9, 0.25, 3.2 if who else 4.0), at + Vector3(-0.5, -0.1, 0), delta)
		return
	var s: WrestlerModel = shown[_speaker]
	var face := s.position + Vector3(0, 1.62 * s.look.height, 0)
	var toward := (centre - s.position).normalized()      # the way the speaker faces
	var side := toward.cross(Vector3.UP)
	var eye := face + toward * 1.9 + side * 1.25 + Vector3(0, 0.1, 0)
	_ease_camera(eye, face + side * 0.1 + Vector3(0, -0.25, 0), delta)


func _ease_camera(eye: Vector3, at: Vector3, delta: float) -> void:
	var want := Transform3D(Basis.IDENTITY, eye).looking_at(at)
	_cam.global_transform = _cam.global_transform.interpolate_with(want, minf(1.0, delta * 5.0))


## Looking up the aisle at the stage: the wrestler posing, the titantron above, pyro on a loop.
func _stage_view(delta: float) -> void:
	_pivot.rotation.y = lerp_angle(_pivot.rotation.y, 0.25, delta * 4.0)
	_loop_move(delta)
	if _pyro != "":
		_pyro_wait += delta
		if _pyro_wait > Pyro.show_time(_pyro) + 1.6:
			_fire_pyro()
	var s := Arena.stage_point()
	_ease_camera(s + Vector3(1.6, 1.8, 9.5), s + Vector3(-2.4, 2.4, 0.0), delta)


func _loop_move(delta: float) -> void:
	if _move[0] != "" and (not _hero.anim_player.is_playing() or _hero.anim_player.current_animation != _move[0]):
		_move_wait += delta
		if _move_wait > 0.8:       # a beat on the final pose, then again
			_move_wait = 0.0
			_start_move()
