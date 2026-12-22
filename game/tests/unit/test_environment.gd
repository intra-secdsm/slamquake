extends GutTest
## Leaving/entering the ring, over-the-top falls, turnbuckles, chairs, tables, count-outs.

const S := Wrestler.State

class Scripted:
	extends WrestlerController
	var hold_move := Vector3.ZERO
	var hold_run := false
	var press := ""

	func update(_w: Wrestler, _d: float) -> void:
		clear_one_shots()
		move = hold_move
		run_held = hold_run
		match press:
			"punch": punch = true
			"kick": kick = true
			"grapple": grapple = true
			"block": block_pressed = true
		press = ""

var m: Match
var a: Wrestler
var b: Wrestler
var ca: Scripted
var cb: Scripted
var lim: float
## Bare unmodified model at the origin: its animations are the authored (1.0 scale)
## source, so its root curve is the absolute reference for issue #8 checks.
var ref: Node3D
var ref_tracks: Dictionary = {}   # anim name -> root position track index


func before_each() -> void:
	GameState.rules = "normal"
	GameState.match_entrants = [
		{"roster": 0, "control": "cpu", "slot": 0, "difficulty": 0},
		{"roster": 1, "control": "cpu", "slot": 1, "difficulty": 0},
	]
	m = load("res://match/match.tscn").instantiate()
	add_child_autofree(m)
	a = m.wrestlers[0]
	b = m.wrestlers[1]
	ca = Scripted.new()
	cb = Scripted.new()
	a.controller = ca
	b.controller = cb
	a.infinite_health = false
	b.infinite_health = false
	lim = float(Ring.spec()["post_half"]) - Wrestler.ROPE_MARGIN
	ref = WrestlerModel.MODEL_SCENE.instantiate()
	add_child_autofree(ref)
	for name in ["exit_ring", "enter_ring", "climb_corner", "climb_down"]:
		ref_tracks[name] = _root_track_of(ref.get_node("AnimationPlayer").get_animation(name))
	assert_gte(ref_tracks["exit_ring"], 0, "reference has resolvable root tracks")
	await wait_physics_frames(3)
	# Loading takes longer than a frame. The engine then runs the physics steps it missed in one go, during which no
	# animation advances. Start after that.
	await wait_process_frames(2)


func _place(w: Wrestler, at: Vector3, face: Vector3) -> void:
	w.global_position = at
	w.rotation.y = atan2(face.x, face.z)


func _wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await wait_physics_frames(1)
	return cond.call()


func _root_track_of(anim: Animation) -> int:
	for i in anim.get_track_count():
		if anim.track_get_type(i) == Animation.TYPE_POSITION_3D and String(anim.track_get_path(i)).ends_with(":root"):
			return i
	return -1


## Authored root Y of `name` at time `t` (linear key interpolation, matching the
## imported tracks), read from the untouched reference animation.
func _ref_y_at(name: String, t: float) -> float:
	var ap: AnimationPlayer = ref.get_node("AnimationPlayer")
	var anim: Animation = ap.get_animation(name)
	var ti: int = ref_tracks[name]
	var k := 0
	var n := anim.track_get_key_count(ti)
	while k + 1 < n and anim.track_get_key_time(ti, k + 1) < t:
		k += 1
	var t0: float = anim.track_get_key_time(ti, k)
	var v0: Vector3 = anim.track_get_key_value(ti, k)
	var k1 := mini(k + 1, n - 1)
	var t1: float = anim.track_get_key_time(ti, k1)
	var v1: Vector3 = anim.track_get_key_value(ti, k1)
	if is_zero_approx(t1 - t0):
		return v0.y
	return lerpf(v0.y, v1.y, clampf((t - t0) / (t1 - t0), 0.0, 1.0))


## World-space Y of the wrestler's root bone (body, not the game node).
func _root_world(w: Wrestler) -> float:
	var sk: Skeleton3D = w.model.skeleton
	return (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("root"))).origin.y


func _set_height(w: Wrestler, h: float) -> void:
	var l := w.model.look.duplicate()
	l.height = h
	w.model.look = l


## Samples a root-motion state mid-clip: the body's world root Y must equal the
## authored absolute curve (reference model) offset by the state's start height, at
## every supported height - never the height-scaled curve.
func _sample_root_state(anim: String, start_y: float, h: float) -> bool:
	var length: float = a.model.anim_player.get_animation(anim).length
	for f in [0.35, 0.65, 0.9]:
		var target: float = f * length
		assert_true(await _wait_until(func() -> bool: return a.model.anim_player.current_animation_position >= target, 90),
			"%s reached t=%.2f (h=%.2f)" % [anim, target, h])
		var t: float = a.model.anim_player.current_animation_position
		assert_almost_eq(_root_world(a) - start_y, _ref_y_at(anim, t), 0.03,
			"%s root is absolute at t=%.2f (h=%.2f)" % [anim, t, h])
	return true


func test_push_into_ropes_rolls_out_then_back_in() -> void:
	_place(b, Vector3(-2, Ring.canvas_height(), -2), Vector3.FORWARD)
	_place(a, Vector3(lim - 0.2, Ring.canvas_height(), 0.3), Vector3.RIGHT)
	ca.hold_move = Vector3.RIGHT
	assert_true(await _wait_until(func() -> bool: return a.state == S.EXIT_RING, 90), "started rolling out")
	assert_true(await _wait_until(func() -> bool: return a.state == S.IDLE, 120), "landed")
	assert_true(a.outside, "on the floor")
	assert_lt(a.global_position.y, 0.3)
	ca.hold_move = Vector3.LEFT
	assert_true(await _wait_until(func() -> bool: return a.state == S.ENTER_RING, 90), "started climbing in")
	assert_true(await _wait_until(func() -> bool: return a.state == S.IDLE, 120))
	assert_false(a.outside, "back in the ring")
	assert_almost_eq(a.global_position.y, Ring.canvas_height(), 0.1)


func test_big_hit_near_ropes_sends_victim_over_the_top() -> void:
	_place(b, Vector3(lim - 0.1, Ring.canvas_height(), 0.0), Vector3.LEFT)
	_place(a, Vector3(lim - 1.0, Ring.canvas_height(), 0.0), Vector3.RIGHT)
	b.receive_strike(a, Strikes.get_move("clothesline"))
	await wait_physics_frames(1)
	assert_eq(b.state, S.FALL_OUT)
	assert_true(await _wait_until(func() -> bool: return b.state == S.DOWN, 120), "down on the floor")
	assert_true(b.outside)
	assert_lt(b.global_position.y, 0.3)


func test_rope_toss_through_the_table() -> void:
	# the table sits on the +x floor at z = 0
	_place(a, Vector3(lim - 1.2, Ring.canvas_height(), 0.0), Vector3.RIGHT)
	_place(b, Vector3(lim - 0.3, Ring.canvas_height(), 0.0), Vector3.LEFT)
	await wait_physics_frames(2)
	ca.press = "grapple"
	assert_true(await _wait_until(func() -> bool: return a.state == S.TIEUP, 20))
	ca.hold_move = Vector3.RIGHT
	ca.hold_run = true
	assert_true(await _wait_until(func() -> bool: return a.state == S.PAIRED, 30), "toss started")
	ca.hold_run = false
	ca.hold_move = Vector3.ZERO
	assert_eq(a._pair.get("id", ""), "rope_toss")
	assert_true(await _wait_until(func() -> bool: return b.state == S.DOWN, 120), "landed")
	assert_true(b.outside)
	assert_false(m.tables[0].intact, "table smashed")


func _step_onto_apron(out: Vector3) -> void:
	_place(a, out * lim + Vector3.UP * Ring.canvas_height(), out)
	ca.hold_move = out
	ca.press = "grapple"
	await wait_physics_frames(2)
	ca.hold_move = Vector3.ZERO
	assert_eq(a.state, S.APRON_OUT)
	assert_true(await _wait_until(func() -> bool: return a.state == S.LEDGE, 55))
	assert_false(a.outside)
	assert_false(a.on_apron(), "the legal wrestler remains in play")
	assert_gt(a.global_position.dot(out), float(Ring.spec().post_half))
	assert_lt(a.global_position.dot(out), Ring.canvas_half())


func test_apron_returns_to_the_same_edge(p = use_parameters([
		[Vector3.RIGHT, 0.88, "block"], [Vector3.LEFT, 1.12, "grapple"],
		[Vector3.FORWARD, 1.0, ""], [Vector3.BACK, 1.0, "block"]])) -> void:
	_set_height(a, p[1])
	_place(b, Vector3.UP * Ring.canvas_height(), Vector3.RIGHT)
	await _step_onto_apron(p[0])
	ca.press = p[2]
	assert_true(await _wait_until(func() -> bool: return a.state == S.APRON_BACK, 165))
	assert_true(await _wait_until(func() -> bool: return a.state == S.IDLE, 70))
	assert_almost_eq(a.global_position.dot(p[0]), lim, 0.04)
	assert_gt(a.facing().dot(-p[0]), 0.99)
	assert_false(a.outside)
	assert_eq(a.collision_layer, 2)


func test_apron_attacks_land_on_the_floor(p = use_parameters([
		["punch", "dive_apron_elbow"], ["kick", "dive_apron_splash"], ["kick", "crossbody"]])) -> void:
	_place(b, Vector3(-5.0, 0, 0), Vector3.RIGHT)
	b.outside = true
	if p[1] != "crossbody":
		b._go_down(3.0)
	await _step_onto_apron(Vector3.LEFT)
	var landings := []
	a.landed_on_canvas.connect(func(_w, at, _strength, _finisher): landings.append(at.y))
	var hp := b.health
	ca.press = p[0]
	await wait_physics_frames(2)
	assert_eq(a.state, S.DIVE)
	assert_eq(a._dive_kind, p[1])
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE_LAND, 60))
	assert_eq(landings, [0.0])
	assert_lt(b.health, hp)
	assert_true(a.outside)
	assert_true(await _wait_until(func() -> bool: return a.state == S.DOWN, 70))
	assert_lt(a.global_position.y, 0.1)
	assert_gt(m.outside_count(), 0)


func test_apron_dive_can_be_dodged(p = use_parameters(["roll_in", "sidestep"])) -> void:
	_place(b, Vector3(-4, 0, 0), Vector3.RIGHT)
	b.outside = true
	await _step_onto_apron(Vector3.LEFT)
	ca.press = "punch"
	await wait_physics_frames(3)
	var hp := a.health
	var theirs := b.health
	var landing := a._dive_to
	if p == "roll_in":
		b._start_root_anim(S.ENTER_RING, "enter_ring")
	else:
		cb.hold_move = Vector3.BACK
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE_LAND, 55))
	assert_eq(a._dive_to, landing)
	assert_eq(b.health, theirs)
	assert_lt(a.health, hp)
	assert_true(a.outside)


func test_apron_dive_without_a_floor_target_is_a_miss() -> void:
	_place(b, Vector3.UP * Ring.canvas_height(), Vector3.RIGHT)
	await _step_onto_apron(Vector3.LEFT)
	var hp := a.health
	ca.press = "kick"
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE_LAND, 60))
	assert_eq(a._dive_kind, "whiff")
	assert_lt(a.health, hp)
	assert_true(a.outside)


func test_apron_crossbody_breaks_the_table(p = use_parameters([true, false])) -> void:
	a.ragdoll_falls = p
	b.ragdoll_falls = p
	_place(b, Vector3(5.2, 0, 0), Vector3.LEFT)
	b.outside = true
	await _step_onto_apron(Vector3.RIGHT)
	assert_true(m.tables[0].intact)
	var hp := a.health
	ca.press = "kick"
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE_LAND, 60))
	assert_false(m.tables[0].intact)
	assert_lt(a.health, hp)
	assert_true(await _wait_until(func() -> bool: return a.state == S.DOWN, 70))
	assert_lt(a.global_position.y, 0.1)


func test_cpu_follows_to_the_apron_and_rechecks_the_target(p = use_parameters([true, false])) -> void:
	_place(a, Vector3(-lim, Ring.canvas_height(), 0), Vector3.LEFT)
	_place(b, Vector3(-4.8, 0, 0), Vector3.RIGHT)
	b.outside = true
	b._go_down(4.0)
	var cpu := CpuController.new(3, 104)
	cpu._follow_outside = true
	cpu._target_was_outside = true
	a.controller = cpu
	assert_true(await _wait_until(func() -> bool: return a.state == S.LEDGE, 60))
	if p:
		b._start_root_anim(S.ENTER_RING, "enter_ring")
		assert_true(await _wait_until(func() -> bool: return a.state == S.APRON_BACK, 30))
	else:
		assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE, 30))


func _contest_apron(out: Vector3) -> void:
	_place(b, Vector3.UP * Ring.canvas_height(), out)
	await _step_onto_apron(out)
	_place(b, out * lim + Vector3.UP * Ring.canvas_height(), out)


func test_strike_knocks_a_braced_wrestler_to_the_floor(p = use_parameters([true, false])) -> void:
	a.ragdoll_falls = p
	await _contest_apron(Vector3.RIGHT)
	var hp := a.health
	var impacts := []
	a.landed_outside.connect(func(_w, at): impacts.append(at))
	cb.press = "punch"
	assert_true(await _wait_until(func() -> bool: return a.state == S.FALL_OUT, 30))
	assert_eq(a._root_anim, "apron_fall")
	assert_eq(a.model.anim_player.current_animation.begins_with("ragdoll_"), p)
	assert_true(await _wait_until(func() -> bool: return a.state == S.DOWN, 90))
	assert_eq(impacts.size(), 1)
	assert_false(m.tables[0].intact)
	assert_lt(a.health, hp)
	assert_true(a.outside)
	assert_lt(a.global_position.y, 0.1)
	assert_eq(a.collision_layer, 2)


func test_grapple_suplexes_the_apron_opponent_inside() -> void:
	await _contest_apron(Vector3.FORWARD)
	var hp := a.health
	cb.press = "grapple"
	await wait_physics_frames(2)
	assert_eq(b._pair.get("id"), "apron_suplex")
	assert_true(await _wait_until(func() -> bool: return a.state == S.DOWN, 135))
	assert_false(a.outside)
	assert_lt(a.global_position.length(), 2.0)
	assert_eq(b.state, S.GETUP)
	assert_lt(a.health, hp)
	assert_eq(a.collision_layer, 2)


func test_pull_over_the_ropes_preserves_the_apron_stance(p = use_parameters([0.88, 1.12])) -> void:
	_set_height(a, p)
	_set_height(b, 2.0 - p)
	await _contest_apron(Vector3.LEFT)
	var start := a.global_position
	ca.hold_move = Vector3.RIGHT
	ca.press = "grapple"
	await wait_physics_frames(2)
	ca.hold_move = Vector3.ZERO
	assert_eq(a._pair.get("id"), "apron_pull")
	assert_true(await _wait_until(func() -> bool: return b.state == S.DOWN, 110))
	assert_true(b.outside)
	assert_lt(b.global_position.y, 0.1)
	assert_eq(a.state, S.LEDGE)
	assert_lt(a.global_position.distance_to(start), 0.01)
	assert_false(a.outside)
	ca.press = "kick"
	await wait_physics_frames(2)
	assert_eq(a._dive_kind, "dive_apron_splash")
	assert_eq(a._dive_target, b)


func test_apron_grabs_cannot_reach_the_floor() -> void:
	_place(b, Vector3(-3.95, 0, 0), Vector3.RIGHT)
	b.outside = true
	await _step_onto_apron(Vector3.LEFT)
	assert_false(a.can_be_hit(b))
	assert_null(a.apron_grab_target())
	var hp := a.health
	cb.press = "punch"
	await wait_physics_frames(18)
	assert_eq(a.state, S.LEDGE)
	assert_eq(a.health, hp)
	ca.hold_move = Vector3.RIGHT
	ca.press = "grapple"
	await wait_physics_frames(2)
	assert_eq(a.state, S.APRON_BACK)


func test_cpu_can_pull_a_nearby_opponent_through_the_table() -> void:
	await _contest_apron(Vector3.RIGHT)
	a.controller = CpuController.new(3, 107)
	assert_true(await _wait_until(func() -> bool: return a.state == S.PAIRED, 35))
	assert_eq(a._pair.get("id"), "apron_pull")
	assert_true(await _wait_until(func() -> bool: return b.state == S.DOWN, 110))
	assert_false(m.tables[0].intact)
	assert_true(b.outside)
	assert_eq(a.state, S.LEDGE)


func test_cpu_responds_to_a_vulnerable_apron_opponent() -> void:
	await _contest_apron(Vector3.BACK)
	b.controller = CpuController.new(3, 108)
	assert_true(await _wait_until(func() -> bool: return a.state in [S.PAIRED, S.FALL_OUT], 60))


func _cpu_on_the_apron(out: Vector3, patient: bool, error: float = 0.0) -> CpuController:
	await _step_onto_apron(out)
	var cpu := CpuController.new(3, 5)
	cpu._ledge_rolled = true
	cpu._ledge_patient = patient
	cpu._ledge_error = error
	a.controller = cpu
	return cpu


func test_cpu_goes_out_to_the_apron_to_springboard_at_a_downed_opponent(p = use_parameters([
		Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK])) -> void:
	_place(a, p * (lim - 0.6) + Vector3.UP * Ring.canvas_height(), -p)
	_place(b, -p * 0.4 + Vector3.UP * Ring.canvas_height(), p)
	b._go_down(6.0)
	await wait_physics_frames(2)
	var cpu := CpuController.new(3, 5)
	assert_eq(cpu._spring_side(a, b), p, "the side behind it, the shortest walk")
	cpu._ledge_side = p
	cpu._climb_think = 99.0
	a.controller = cpu
	assert_true(await _wait_until(func() -> bool: return a.state == S.LEDGE, 120), "walked to the ropes and stepped out")
	var hp := b.health
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE, 60))
	assert_true(String(a._dive_kind).begins_with("dive_spring_"), "springs back in")
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE_LAND, 120))
	assert_lt(b.health, hp)


func test_cpu_waits_for_a_downed_opponent_to_rise_into_the_crossbody(p = use_parameters([true, false])) -> void:
	_place(b, Vector3(0.4, Ring.canvas_height(), 0), Vector3.RIGHT)
	await _cpu_on_the_apron(Vector3.RIGHT, false, 0.0 if p else -0.35)
	b._enter(S.DOWN)
	b._down_left = 0.3           # not down long enough to land on
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE, 120))
	assert_eq(b.state, S.GETUP, "jumps while they're getting up")
	assert_eq(a._dive_kind, "crossbody")
	var hp := b.health
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE_LAND, 90))
	if p:
		assert_lt(b.health, hp, "catches them just after they're up")
	else:
		assert_eq(b.health, hp, "too early: the wake-up protection still holds")


func test_a_patient_cpu_on_the_apron_gives_up_if_nobody_comes() -> void:
	_place(b, Vector3(0.0, Ring.canvas_height(), 0), Vector3.RIGHT)
	await _cpu_on_the_apron(Vector3.RIGHT, true)
	assert_true(await _wait_until(func() -> bool: return a.state != S.LEDGE, 170))
	assert_eq(a.state, S.APRON_BACK)
	assert_gt(a.global_position.x, lim, "it waited out there")


func test_cpu_springboards_keep_clear_of_the_tag_corners() -> void:
	var cpu := CpuController.new(3, 5)
	_place(a, Vector3(-2.4, Ring.canvas_height(), -2.0), Vector3.FORWARD)
	assert_almost_eq(cpu._ledge_spot(a, Vector3.FORWARD).x, -1.5, 0.01)
	a.teammate = b
	assert_almost_eq(cpu._ledge_spot(a, Vector3.FORWARD).x, -0.5, 0.01)
	assert_almost_eq(cpu._ledge_spot(a, Vector3.BACK).x, -1.5, 0.01)
	a.teammate = null


func test_climb_and_elbow_drop_from_the_top() -> void:
	var corner := Ring.corner(0)
	_place(a, Vector3(corner.x - 0.6, Ring.canvas_height(), corner.z - 0.6), Vector3(1, 0, 1).normalized())
	_place(b, Vector3(corner.x - 2.2, Ring.canvas_height(), corner.z - 2.2), Vector3.FORWARD)
	b._go_down(20.0)
	await wait_physics_frames(2)
	ca.press = "grapple"
	assert_true(await _wait_until(func() -> bool: return a.state == S.PERCH, 120), "perched on the turnbuckle")
	assert_gt(a.global_position.y, Ring.canvas_height() + 1.0)
	var hp := b.health
	ca.press = "punch"
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE_LAND, 90), "dived")
	assert_lt(b.health, hp, "elbow landed")
	assert_true(await _wait_until(func() -> bool: return a.is_on_floor(), 60))
	assert_almost_eq(a.global_position.y, Ring.canvas_height(), 0.1)


func test_perched_wrestler_can_be_knocked_off() -> void:
	var corner := Ring.corner(1)
	_place(a, Vector3(corner.x + 0.6, Ring.canvas_height(), corner.z - 0.6), Vector3(-1, 0, 1).normalized())
	_place(b, Vector3(0, Ring.canvas_height(), -2.5), Vector3.FORWARD)
	await wait_physics_frames(2)
	ca.press = "grapple"
	assert_true(await _wait_until(func() -> bool: return a.state == S.PERCH, 120))
	b.global_position = a.global_position - a.facing() * 0.0 + Vector3(0.7, 0, -0.7)
	b.global_position.y = Ring.canvas_height()
	a.receive_strike(b, Strikes.get_move("jab"))
	assert_eq(a.state, S.KNOCKDOWN)
	assert_true(await _wait_until(func() -> bool: return a.state == S.DOWN, 90))
	assert_almost_eq(a.global_position.y, Ring.canvas_height(), 0.1, "fell to the canvas")


## Knocked off the top rope, a wrestler is "down" and in the ring region while still in
## the air. Picking them up then would lift the attacker onto that airborne anchor, so
## ground moves also need a similar height (issue #2 follow-up).
func test_no_pickup_of_a_wrestler_falling_off_the_turnbuckle() -> void:
	var corner := Ring.corner(1)
	_place(a, Vector3(corner.x + 0.6, Ring.canvas_height(), corner.z - 0.6), Vector3(-1, 0, 1).normalized())
	_place(b, Vector3(0, Ring.canvas_height(), -2.5), Vector3.FORWARD)
	await wait_physics_frames(2)
	ca.press = "grapple"
	assert_true(await _wait_until(func() -> bool: return a.state == S.PERCH, 120), "perched")
	_place(b, a.global_position + Vector3(0.7, 0, -0.7), Vector3(-1, 0, 1).normalized())
	b.global_position.y = Ring.canvas_height()
	await wait_physics_frames(1)
	a.receive_strike(b, Strikes.get_move("jab"))
	assert_eq(a.state, S.KNOCKDOWN, "knocked off the top")
	# the setup this test is about: down, same region, in flat reach, but well above the canvas
	assert_true(a.is_down())
	assert_eq(a.outside, b.outside, "both count as in the ring")
	assert_gt(a.global_position.y - b.global_position.y, Wrestler.GROUND_REACH_Y, "still in the air")
	assert_lt(a.distance_to_body(b.global_position), Wrestler.GROUND_RANGE, "in flat ground reach")
	cb.press = "grapple"
	for i in 10:
		await wait_physics_frames(1)
		assert_ne(b.state, S.PAIRED, "no pickup of an airborne opponent (frame %d)" % i)
		assert_almost_eq(b.global_position.y, Ring.canvas_height(), 0.1,
			"attacker stays on the canvas (frame %d)" % i)
	assert_true(await _wait_until(func() -> bool: return a.state == S.DOWN, 90), "landed")
	assert_almost_eq(a.global_position.y, Ring.canvas_height(), 0.1, "fell to the canvas")


func test_chair_shot_is_a_disqualification_in_normal_rules() -> void:
	var chair := m.chairs[0]
	_place(a, chair.global_position + Vector3(0.6, 0, 0), Vector3.LEFT)
	_place(b, chair.global_position + Vector3(1.6, 0, 0), Vector3.LEFT)
	a.outside = true
	b.outside = true
	await wait_physics_frames(10)
	ca.press = "grapple"
	assert_true(await _wait_until(func() -> bool: return a.held_item != null, 60), "picked up the chair")
	await _wait_until(func() -> bool: return a.state == S.IDLE, 60)
	a.global_position += Vector3(0, 0, 0.5)
	await wait_physics_frames(5)
	var hand := a.model.skeleton.global_transform * a.model.skeleton.get_bone_global_pose(a.model.skeleton.find_bone("hand.R")).origin
	assert_lt(chair.global_position.distance_to(hand), 0.6, "chair travels with the hand")
	a.rotation.y = atan2(b.global_position.x - a.global_position.x, b.global_position.z - a.global_position.z)
	b.global_position = a.global_position + a.facing() * 1.0
	ca.press = "punch"
	assert_true(await _wait_until(func() -> bool: return m.winner != null, 90), "match ended")
	assert_eq(b.state, S.CELEBRATE, "victim wins by DQ")


func test_count_out() -> void:
	m.count_period = 0.03
	_place(b, Vector3(Ring.canvas_half() + 0.8, 0.1, 0.0), Vector3.LEFT)
	b.outside = true
	assert_true(await _wait_until(func() -> bool: return m.winner != null, 200), "counted out")
	assert_eq(a.state, S.CELEBRATE)


func test_cpu_route_back_in_goes_round_the_table() -> void:
	# from behind the ringside table, the CPU heads for the gap past its end instead of
	# walking into it (which stalled no-DQ matches: no count-out to end them)
	var cpu := CpuController.new(3, 1)
	for z in [-0.8, -0.3, 0.0, 0.3, 0.8, 1.2]:
		_place(a, Vector3(5.4, 0, z), Vector3.LEFT)
		var v := cpu._toward_ring(a)
		assert_gt(absf(v.z), 0.9, "from z=%.1f it walks along the table, not into it (%s)" % [z, v])
		assert_lt(v.z, 0.0, "towards the end away from the steel steps")
	m.tables[0].smash()
	_place(a, Vector3(5.4, 0, 0.0), Vector3.LEFT)
	assert_almost_eq(cpu._toward_ring(a), Vector3.LEFT, Vector3.ONE * 0.01, "once it's broken, straight in")


func test_cpu_heads_back_in_after_a_brawl_that_never_pauses() -> void:
	# A no-DQ brawl on the floor went on for minutes: the time outside only counted while
	# the CPU stood idle, and throws, knockdowns and getting up left almost no idle time.
	GameState.rules = "nodq"
	_place(a, Vector3(Ring.canvas_half() + 1.2, 0, 0.5), Vector3.LEFT)
	_place(b, Vector3(Ring.canvas_half() + 1.2, 0, -0.5), Vector3.LEFT)
	a.outside = true
	b.outside = true
	var cpu := CpuController.new(3, 1)
	a.controller = cpu
	var brawl := func(seconds: float) -> void:
		for st in [S.PAIRED, S.DOWN, S.GETUP, S.TIEUP, S.KNOCKDOWN]:
			a.state = st
			for i in roundi(seconds * 6.0):
				cpu.update(a, 1.0 / 30.0)    # never idle
		a.state = S.IDLE
		cpu.update(a, 1.0 / 60.0)
	brawl.call(5.0)
	assert_false(cpu.move.is_equal_approx(cpu._toward_ring(a)), "5 s in, it is still brawling")
	brawl.call(15.0)
	assert_almost_eq(cpu.move, cpu._toward_ring(a), Vector3.ONE * 0.01,
		"after 20 s of non-stop brawling it heads for the ring, though the opponent is outside too")
	assert_lt(CpuController.LINGER_MAX + 2.0, 20.0, "the test outlasts the longest linger")


func test_letting_go_of_run_stops_a_diagonal_run() -> void:
	# corner to corner, every rope comes before the run wears off: it must still stop
	_place(b, Vector3(-2, Ring.canvas_height(), -2), Vector3.FORWARD)
	_place(a, Vector3(-2, Ring.canvas_height(), 0), Vector3(1, 0, 1).normalized())
	ca.hold_run = true
	ca.hold_move = Vector3(1, 0, 1).normalized()
	assert_true(await _wait_until(func() -> bool: return a.state == S.REBOUND, 120), "ran into the ropes")
	ca.hold_run = false
	ca.hold_move = Vector3.ZERO
	assert_true(await _wait_until(func() -> bool: return a.state == S.IDLE, 300), "stopped running")


func test_two_wrestlers_on_one_corner_spot_stay_on_the_canvas() -> void:
	# both dropped on the same corner spot, as when a whip lands someone in an occupied corner
	var spot := Vector3(lim + 0.18, Ring.canvas_height(), -(lim + 0.18))
	_place(b, spot, Vector3.FORWARD)
	_place(a, spot + Vector3(0, 0.02, 0), Vector3.FORWARD)
	for i in 30:
		await wait_physics_frames(1)
		assert_gt(a.global_position.y, Ring.canvas_height() - 0.1)
		assert_gt(b.global_position.y, Ring.canvas_height() - 0.1)


func test_thrown_over_the_top_lands_inside_the_barricade() -> void:
	# a big throw right by the barricade once left its victim inside the wall
	var mv := Grapples.get_move("quetzal_rana")
	var wall := float(Ring.spec()["barricade_half"])
	for turn in [0.0, PI / 2, PI, -PI / 2]:
		b._anchor = Transform3D(Basis(Vector3.UP, turn), Vector3(0, 0.0, wall - 0.5))
		b._end_paired(mv, "d", a)
		assert_true(b.outside)
		assert_lt(absf(b.global_position.z), wall - 0.3, "this side of the barricade (turned %.1f)" % turn)
		assert_lt(absf(b.global_position.x), wall - 0.3)


## Issue #2: a paired move clamps its anchor to the attacker's region, so a ground move or
## running grapple across the ropes used to teleport the other wrestler across with them.

## Waits for `a`'s action to start and settle back to IDLE; reports whether either wrestler
## entered a paired move along the way.
func _wait_action_settled(frames: int) -> bool:
	var saw_paired := false
	var started := false
	for i in frames:
		if a.state != S.IDLE:
			started = true
		if a.state == S.PAIRED or b.state == S.PAIRED:
			saw_paired = true
		if started and a.state == S.IDLE:
			break
		await wait_physics_frames(1)
	assert_true(started, "action resolved")
	return saw_paired


## (The z offsets keep the scenarios clear of the ringside table, which sits at z = 0.)

func test_ground_offence_cannot_cross_ropes_ring_to_floor() -> void:
	# downed on the floor just past the apron; attacker at the ropes inside
	_place(a, Vector3(lim - 0.2, Ring.canvas_height(), -1.2), Vector3.RIGHT)
	_place(b, Vector3(Ring.canvas_half() + 0.5, 0.0, -1.2), Vector3.LEFT)
	b.outside = true
	b._go_down(20.0)
	await wait_physics_frames(2)
	for press in ["punch", "kick", "grapple"]:
		ca.press = press
		assert_false(await _wait_action_settled(90), "no paired move for %s" % press)
		assert_eq(b.state, S.DOWN, "opponent untouched after %s" % press)
		assert_true(b.outside)
		assert_lt(b.global_position.y, 0.3, "still on the floor after %s" % press)
		assert_almost_eq(b.global_position.x, Ring.canvas_half() + 0.5, 0.1, "not dragged to the canvas")


func test_ground_offence_cannot_cross_ropes_floor_to_ring() -> void:
	# mirror of the above: downed inside the ropes, attacker standing on the floor
	_place(b, Vector3(lim - 0.2, Ring.canvas_height(), -1.2), Vector3.LEFT)
	b._go_down(20.0)
	_place(a, Vector3(Ring.canvas_half() + 0.5, 0.0, -1.2), Vector3.LEFT)
	a.outside = true
	await wait_physics_frames(2)
	for press in ["punch", "kick", "grapple"]:
		ca.press = press
		assert_false(await _wait_action_settled(90), "no paired move for %s" % press)
		assert_eq(b.state, S.DOWN, "opponent untouched after %s" % press)
		assert_false(b.outside)
		assert_almost_eq(b.global_position.y, Ring.canvas_height(), 0.1, "still on the canvas")


func test_running_grapple_cannot_cross_ropes() -> void:
	# a runner on the floor sprinting at an inside wrestler no longer picks up a back-body-drop
	_place(a, Vector3(lim - 0.4, Ring.canvas_height(), -1.5), Vector3.RIGHT)
	_place(b, Vector3(Ring.canvas_half() + 1.2, 0.0, -1.5), Vector3.LEFT)
	b.outside = true
	cb.hold_run = true
	cb.hold_move = Vector3.LEFT
	assert_true(await _wait_until(func() -> bool: return b.state == S.RUN, 30), "runner is running")
	# the runner reaches the apron edge (and grapple range) a moment later
	var in_range := func() -> bool:
		return Vector2(b.global_position.x - a.global_position.x,
			b.global_position.z - a.global_position.z).length() < 1.8
	assert_true(await _wait_until(in_range, 60), "runner in range")
	ca.press = "grapple"
	assert_false(await _wait_action_settled(90), "no back-body-drop across the ropes")
	assert_true(b.outside)
	assert_lt(b.global_position.y, 0.3, "runner not lifted onto the canvas")
	cb.hold_run = false
	cb.hold_move = Vector3.ZERO


func test_running_grapple_cannot_cross_ropes_mirror() -> void:
	# the mirror: an in-ring runner at the ropes cannot be back-body-dropped onto the floor
	_place(a, Vector3(Ring.canvas_half() + 0.35, 0.0, -1.5), Vector3.LEFT)
	a.outside = true
	# start the runner well inside its in-range window (it runs for a few frames before the
	# ropes stop it, and the floor attacker never moves on its own)
	_place(b, Vector3(1.2, Ring.canvas_height(), -1.5), Vector3.RIGHT)
	cb.hold_run = true
	cb.hold_move = Vector3.RIGHT
	var in_range := func() -> bool:
		return Vector2(b.global_position.x - a.global_position.x,
			b.global_position.z - a.global_position.z).length() < 1.8
	assert_true(await _wait_until(func() -> bool: return b.is_running() and in_range.call(), 40),
		"runner in range")
	ca.press = "grapple"
	assert_false(await _wait_action_settled(90), "no back-body-drop across the ropes")
	assert_false(b.outside)
	assert_almost_eq(b.global_position.y, Ring.canvas_height(), 0.1, "runner not dumped to the floor")
	cb.hold_run = false
	cb.hold_move = Vector3.ZERO


func test_ground_moves_still_work_within_the_same_region() -> void:
	# same-region ground offence must keep working: a floor punch on a floor opponent
	_place(a, Vector3(4.4, 0.0, 2.4), Vector3.RIGHT)
	_place(b, Vector3(5.5, 0.0, 2.4), Vector3.RIGHT)
	a.outside = true
	b.outside = true
	b._go_down(20.0)
	await wait_physics_frames(2)
	ca.press = "punch"
	assert_true(await _wait_until(func() -> bool: return a.state == S.PAIRED, 30), "ground punch started")
	assert_lt(a.global_position.y, 0.3, "attacker stayed on the floor")
	assert_lt(b.global_position.y, 0.3, "opponent stayed on the floor")


func test_cpu_with_a_chair_squares_up_before_swinging() -> void:
	# swinging at someone beside you only hits air; a CPU once did that forever
	GameState.rules = "nodq"
	var chair := m.chairs[0]
	_place(a, chair.global_position + Vector3(0.6, 0, 0), Vector3.LEFT)
	_place(b, chair.global_position + Vector3(1.6, 0, 0), Vector3.LEFT)
	a.outside = true
	b.outside = true
	await wait_physics_frames(10)
	ca.press = "grapple"
	assert_true(await _wait_until(func() -> bool: return a.held_item != null, 60), "picked up the chair")
	await _wait_until(func() -> bool: return a.state == S.IDLE, 60)
	b.global_position = a.global_position + a.facing().rotated(Vector3.UP, PI / 2) * 0.9   # right beside
	var hp := b.health
	a.controller = CpuController.new(3, 1)
	assert_true(await _wait_until(func() -> bool: return b.health < hp, 240), "the chair connected")


func test_route_back_in_steps_round_the_steel_steps() -> void:
	# an illegal partner sent back to the apron once walked onto the steps and stuck there
	for start in [Vector3(-4.3, 0, -2.3), Vector3(4.3, 0, 2.3)]:
		_place(a, start, Vector3.FORWARD)
		var v := a.route_into_ring()
		assert_eq(signf(v.z), -signf(start.z), "from %s, along the side away from the steps (%s)" % [start, v])
		assert_gt(absf(v.z), 0.8)


## Issue #8: the roll out of the ring and the climb back in are driven by clips whose
## root motion encodes the absolute canvas-to-floor travel. For every supported height
## the body must follow that authored curve (not a height-scaled one), and the landing
## must be at the arena's absolute floor/canvas height.
func test_exit_and_enter_root_motion_is_absolute_for_all_heights() -> void:
	for h in [0.88, 1.0, 1.12]:
		_set_height(a, h)
		_place(b, Vector3(-2, Ring.canvas_height(), -2), Vector3.FORWARD)
		_place(a, Vector3(lim - 0.2, Ring.canvas_height(), 0.3), Vector3.RIGHT)
		ca.hold_move = Vector3.RIGHT
		assert_true(await _wait_until(func() -> bool: return a.state == S.EXIT_RING, 90), "exit started (h=%.2f)" % h)
		assert_true(await _sample_root_state("exit_ring", Ring.canvas_height(), h))
		ca.hold_move = Vector3.ZERO
		assert_true(await _wait_until(func() -> bool: return a.state == S.IDLE, 150), "landed (h=%.2f)" % h)
		assert_true(a.outside, "on the floor (h=%.2f)" % h)
		assert_almost_eq(a.global_position.y, 0.0, 0.05, "floor is absolute (h=%.2f)" % h)
		ca.hold_move = Vector3.LEFT
		assert_true(await _wait_until(func() -> bool: return a.state == S.ENTER_RING, 90), "enter started (h=%.2f)" % h)
		assert_true(await _sample_root_state("enter_ring", 0.0, h))
		ca.hold_move = Vector3.ZERO
		assert_true(await _wait_until(func() -> bool: return a.state == S.IDLE, 150), "climbed back in (h=%.2f)" % h)
		assert_false(a.outside, "back in the ring (h=%.2f)" % h)
		assert_almost_eq(a.global_position.y, Ring.canvas_height(), 0.05, "canvas is absolute (h=%.2f)" % h)


## Issue #8: the turnbuckle climb and the climb back down are the same contract at the
## top rope: the body tracks the authored absolute curve from the node's start height.
func test_climb_and_climb_down_root_motion_is_absolute_for_all_heights() -> void:
	var corner := Ring.corner(0)
	for h in [0.88, 1.0, 1.12]:
		_set_height(a, h)
		_place(b, Vector3(-3, Ring.canvas_height(), -3), Vector3.FORWARD)
		_place(a, Vector3(corner.x - 0.6, Ring.canvas_height(), corner.z - 0.6), Vector3(1, 0, 1).normalized())
		ca.hold_move = Vector3.ZERO
		ca.press = "grapple"
		assert_true(await _wait_until(func() -> bool: return a.state == S.CLIMB, 120), "climb started (h=%.2f)" % h)
		assert_true(await _sample_root_state("climb_corner", Ring.canvas_height(), h))
		assert_true(await _wait_until(func() -> bool: return a.state == S.PERCH, 120), "perched (h=%.2f)" % h)
		assert_almost_eq(a.global_position.y, Ring.canvas_height() + 1.25, 0.1, "top rope is absolute (h=%.2f)" % h)
		ca.press = "grapple"
		assert_true(await _wait_until(func() -> bool: return a.state == S.CLIMB_DOWN, 120), "climb down started (h=%.2f)" % h)
		var start_y: float = a.global_position.y
		assert_true(await _sample_root_state("climb_down", start_y, h))
		assert_true(await _wait_until(func() -> bool: return a.state == S.IDLE, 150), "back on the canvas (h=%.2f)" % h)
		assert_almost_eq(a.global_position.y, Ring.canvas_height(), 0.1, "canvas is absolute (h=%.2f)" % h)


## Every pose `w`'s mixer applies: its state and the root bone's world position, read after
## the animation is applied (not just when the state changes).
func _trace_root(w: Wrestler) -> Array:
	var trace: Array = []
	w.model.anim_player.mixer_applied.connect(func() -> void:
		var sk: Skeleton3D = w.model.skeleton
		trace.append({"state": w.state, "root": sk.global_transform * sk.get_bone_global_pose(sk.find_bone("root")).origin}))
	return trace


## Landing from root motion into DOWN: across the handoff and the frames after it the body
## doesn't jump (the DOWN blend once kept the outgoing clip's 1.15 m drop for a moment after
## the wrestler was moved to the floor), and it stays on the floor.
func _assert_lands_without_a_jump(trace: Array, from: S, label: String) -> void:
	var i := -1
	for k in range(1, trace.size()):
		if trace[k - 1]["state"] == from and trace[k]["state"] == S.DOWN:
			i = k
			break
	assert_gt(i, 4, "%s: saw the handoff into DOWN" % label)
	if i <= 4 or trace.size() < i + 21:
		return
	var worst := 0.0
	for k in range(i - 4, i + 20):
		worst = maxf(worst, (trace[k + 1]["root"] - trace[k]["root"]).length())
	assert_lt(worst, 0.1, "%s: biggest root step per frame around the landing %.3f m" % [label, worst])
	var lowest := INF
	for k in range(i, i + 21):
		lowest = minf(lowest, trace[k]["root"].y)
	assert_gt(lowest, -0.03, "%s: lowest root after landing %.3f m (floor 0)" % [label, lowest])


func test_falling_over_the_top_lands_without_a_jump(h = use_parameters([0.88, 1.0, 1.12])) -> void:
	_set_height(b, h)
	_place(b, Vector3(lim - 0.1, Ring.canvas_height(), 1.5), Vector3.LEFT)
	_place(a, Vector3(lim - 1.0, Ring.canvas_height(), 1.5), Vector3.RIGHT)
	await wait_physics_frames(2)
	var trace := _trace_root(b)
	b.receive_strike(a, Strikes.get_move("clothesline"))
	await wait_physics_frames(1)
	assert_eq(b.state, S.FALL_OUT)
	assert_true(await _wait_until(func() -> bool: return b.state == S.DOWN, 120), "down on the floor")
	await wait_physics_frames(25)
	assert_true(b.outside)
	assert_almost_eq(b.global_position.y, 0.0, 0.05, "on the floor")
	_assert_lands_without_a_jump(trace, S.FALL_OUT, "fall-out h=%.2f" % h)


func test_rope_tossed_victim_lands_without_a_jump(p = use_parameters([
		[0.88, 0.88], [0.88, 1.0], [0.88, 1.12], [1.0, 0.88], [1.0, 1.0], [1.0, 1.12],
		[1.12, 0.88], [1.12, 1.0], [1.12, 1.12]])) -> void:
	_set_height(a, p[0])
	_set_height(b, p[1])
	# away from the table at z = 0, so the victim lands on the floor
	_place(a, Vector3(lim - 1.2, Ring.canvas_height(), 1.5), Vector3.RIGHT)
	_place(b, Vector3(lim - 0.3, Ring.canvas_height(), 1.5), Vector3.LEFT)
	await wait_physics_frames(2)
	var trace := _trace_root(b)
	ca.press = "grapple"
	assert_true(await _wait_until(func() -> bool: return a.state == S.TIEUP, 20))
	ca.hold_move = Vector3.RIGHT
	ca.hold_run = true
	assert_true(await _wait_until(func() -> bool: return a.state == S.PAIRED, 30), "toss started")
	ca.hold_run = false
	ca.hold_move = Vector3.ZERO
	assert_eq(a._pair.get("id", ""), "rope_toss")
	assert_true(await _wait_until(func() -> bool: return b.state == S.DOWN, 120), "landed")
	await wait_physics_frames(25)
	assert_true(b.outside)
	assert_almost_eq(b.global_position.y, 0.0, 0.05, "on the floor")
	_assert_lands_without_a_jump(trace, S.PAIRED, "rope toss a=%.2f d=%.2f" % [p[0], p[1]])



func test_ragdoll_floor_slam_reacts_only_on_a_confirmed_break() -> void:
	b.ragdoll_falls = true
	var table := m.tables[0]
	var at := table.global_position
	at.y = 0.0
	a.outside = true
	b.outside = true
	_place(a, at, Vector3.FORWARD)
	_place(b, at + Vector3.FORWARD, Vector3.BACK)
	a._start_paired("body_slam", b)
	assert_eq(b.model.anim_player.current_animation, "body_slam_d")
	assert_true(await _wait_until(func() -> bool: return not table.intact, 90))
	assert_true(b.model.anim_player.current_animation.begins_with("ragdoll_body_slam_d"))
	assert_almost_eq(b.model.anim_player.current_animation_position, 0.98, 0.05)
	assert_eq(b.model.anim_player.speed_scale, 0.0)
	assert_true(await _wait_until(func() -> bool: return b.state == S.DOWN, 50))


func test_a_broken_table_lies_on_the_mats() -> void:
	# The mats were as thick as the table's top, which sank into them, and its legs stood through whoever fell.
	var mats := -INF
	for mesh: MeshInstance3D in m.ring.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var stuff := mesh.mesh.surface_get_material(i)
			if stuff and stuff.resource_name == "floor_mat":
				for point: Vector3 in mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					mats = maxf(mats, (mesh.global_transform * point).y)
	var table := m.tables[0]
	assert_almost_eq(table.global_position.y, mats, 0.003, "it stands on the mats")
	table.smash(Vector3.UP, true)
	var pieces := m.get_children().slice(-FoldingTable.PIECES)
	await wait_physics_frames(110)
	for i in FoldingTable.PIECES:
		var piece: RigidBody3D = pieces[i]
		if i < FoldingTable.SLABS:
			var bounds := piece.global_transform * (piece.get_child(0) as MeshInstance3D).mesh.get_aabb()
			assert_gt(bounds.end.y, mats + 0.015, "piece %d shows" % i)
		else:
			assert_lt(absf(piece.global_basis.y.y), 0.5, "the legs have gone over")


func test_another_landing_breaks_the_table_mid_flight() -> void:
	b.ragdoll_falls = true
	_place(b, Vector3(lim - 0.1, Ring.canvas_height(), 0.0), Vector3.LEFT)
	_place(a, Vector3(lim - 1.0, Ring.canvas_height(), 0.0), Vector3.RIGHT)
	b.receive_strike(a, Strikes.get_move("clothesline"))
	await wait_physics_frames(24)
	var player := b.model.anim_player
	assert_true(player.current_animation.contains("_table_"))
	var time := player.current_animation_position
	m._on_landed_outside(a, m.tables[0].global_position)
	assert_false(player.current_animation.contains("_table_"))
	assert_almost_eq(player.current_animation_position, time, 0.001)
	assert_true(await _wait_until(func() -> bool: return b.state == S.DOWN, 65))


func test_springboards_load_the_top_rope_and_land_inside(p = use_parameters([
		[Vector3.RIGHT, "punch", "dive_spring_elbow", 0.88],
		[Vector3.FORWARD, "kick", "dive_spring_splash", 1.12],
		[Vector3.LEFT, "kick", "crossbody", 1.0],
		[Vector3.BACK, "punch", "crossbody", 1.0]])) -> void:
	_set_height(a, p[3])
	_place(b, Vector3.UP * Ring.canvas_height(), p[0])
	await _step_onto_apron(p[0])
	if p[2] != "crossbody":
		b._go_down(4.0)
	var hp := b.health
	ca.hold_move = -p[0]
	ca.press = p[1]
	await wait_physics_frames(2)
	assert_eq(a.state, S.DIVE)
	assert_eq(a._dive_kind, p[2])
	assert_true(await _wait_until(func() -> bool: return a.state_time >= 0.52, 40))
	assert_almost_eq(a.global_position.y, a._spring_rope.y - 0.18, 0.02)
	assert_true(m.ring.ropes.ropes.any(func(r): return r.level == 2 and r.offset.y < -0.14))
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE_LAND, 60))
	assert_lt(b.health, hp)
	assert_true(Ring.is_inside(a.global_position))
	assert_false(a.outside)
	assert_eq(a.collision_layer, 2)
	assert_eq(m.outside_count(), 0)
	if p[2] == "crossbody":
		assert_true(a._awaiting_mat)
		assert_false(m.ring.is_physics_processing(), "the airborne collision leaves the mat still")
		assert_true(await _wait_until(func() -> bool: return not a._awaiting_mat, 40))
		assert_true(m.ring.is_physics_processing())


func test_springboard_cannot_retarget_a_dodge_or_hit_the_floor(p = use_parameters([true, false])) -> void:
	_place(b, Vector3.UP * Ring.canvas_height(), Vector3.LEFT)
	await _step_onto_apron(Vector3.LEFT)
	if p:
		_place(b, Vector3(-5, 0, 0), Vector3.RIGHT)
		b.outside = true
	ca.hold_move = Vector3.RIGHT
	ca.press = "kick"
	await wait_physics_frames(2)
	var landing := a._dive_to
	if p:
		assert_null(a._dive_target)
	else:
		_place(b, Vector3(0, Ring.canvas_height(), 2.0), Vector3.LEFT)
	var hp := a.health
	var other := b.health
	assert_true(await _wait_until(func() -> bool: return a.state == S.DIVE_LAND, 90))
	assert_eq(a._dive_to, landing)
	assert_lt(a.health, hp)
	assert_eq(b.health, other)
	assert_false(a.outside)
