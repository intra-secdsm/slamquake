extends GutTest
## Wrestler mechanics driven by a scripted controller in a real ring.

class Scripted:
	extends WrestlerController
	var hold_move := Vector3.ZERO
	var hold_run := false
	var hold_block := false
	var press := ""

	func update(_w: Wrestler, _d: float) -> void:
		clear_one_shots()
		move = hold_move
		run_held = hold_run
		block_held = hold_block
		match press:
			"punch": punch = true
			"kick": kick = true
			"mash": mash = true
		press = ""

var ring: Ring
var a: Wrestler
var b: Wrestler
var ca: Scripted
var cb: Scripted


func before_each() -> void:
	ring = Ring.new()
	add_child_autofree(ring)
	a = _spawn(Vector3(-0.5, 0, 0), PI / 2)
	b = _spawn(Vector3(0.5, 0, 0), -PI / 2)
	ca = a.controller
	cb = b.controller
	a.opponents.append(b)
	b.opponents.append(a)
	await wait_physics_frames(5)


func _spawn(at: Vector3, yaw: float) -> Wrestler:
	var w := Wrestler.new()
	w.ring = ring
	w.controller = Scripted.new()
	add_child_autofree(w)
	w.global_position = at + Vector3.UP * Ring.canvas_height()
	w.rotation.y = yaw
	return w


func test_jab_hits_opponent_in_front() -> void:
	ca.press = "punch"
	await wait_physics_frames(20)
	assert_lt(b.health, Wrestler.MAX_HEALTH, "jab landed")
	assert_eq(b.state, Wrestler.State.HITSTUN)


func test_block_negates_damage() -> void:
	cb.hold_block = true
	await wait_physics_frames(3)
	ca.press = "punch"
	await wait_physics_frames(20)
	assert_eq(b.health, Wrestler.MAX_HEALTH)
	assert_eq(b.state, Wrestler.State.BLOCK)


func test_strike_whiffs_out_of_range() -> void:
	b.global_position.x = 2.5
	ca.press = "kick"
	await wait_physics_frames(30)
	assert_eq(b.health, Wrestler.MAX_HEALTH)


func test_combo_ender_knocks_down_then_gets_up() -> void:
	ca.press = "punch"
	await wait_physics_frames(14)
	ca.press = "kick"
	await wait_physics_frames(30)
	assert_true(b.state in [Wrestler.State.KNOCKDOWN, Wrestler.State.DOWN], "kick after jab knocks down")
	# mash to get up; must stand again within a few seconds
	for i in 300:
		cb.press = "mash" if i % 4 == 0 else ""
		await wait_physics_frames(1)
		if b.state == Wrestler.State.IDLE:
			break
	assert_eq(b.state, Wrestler.State.IDLE, "got back up")


func test_running_into_ropes_rebounds_and_reverses() -> void:
	b.global_position = Vector3(0, Ring.canvas_height(), 2.0)  # out of the way
	ca.hold_move = Vector3.RIGHT
	ca.hold_run = true
	var saw_rebound := false
	for i in 120:
		await wait_physics_frames(1)
		if a.state == Wrestler.State.REBOUND:
			saw_rebound = true
		if saw_rebound and a.state == Wrestler.State.RUN:
			break
	assert_true(saw_rebound, "hit the ropes")
	assert_eq(a.state, Wrestler.State.RUN)
	assert_lt(a.facing().x, -0.5, "now running back the other way")


func test_wrestlers_stay_inside_ropes() -> void:
	ca.hold_move = Vector3.BACK
	await wait_physics_frames(150)
	assert_true(Ring.is_inside(a.global_position))
	assert_almost_eq(a.global_position.y, Ring.canvas_height(), 0.05, "standing on the canvas")


func _wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await wait_physics_frames(1)
	return cond.call()


func test_a_stomp_during_the_fall_does_not_cut_the_time_down_short(ragdoll = use_parameters([false, true])) -> void:
	b.ragdoll_falls = ragdoll
	# the down clock still holds what was left of the last time down (nothing, here); a ground
	# hit that lands before the fall has finished must start it, not just add to the leftovers
	b.infinite_health = false
	b.health = 20.0
	b.receive_strike(a, Strikes.get_move("clothesline"))
	assert_true(await _wait_until(func() -> bool: return b.state == Wrestler.State.KNOCKDOWN and b.state_time > 0.3, 40))
	b.receive_ground_hit(a, 6.0)
	assert_eq(b.state, Wrestler.State.DOWN_HIT)
	assert_true(await _wait_until(func() -> bool: return b.state == Wrestler.State.DOWN, 60), "on the mat")
	assert_gt(b.down_time_left(), Wrestler.DOWN_BASE, "a full time down, plus the stomp")


func test_a_running_attack_gives_up_the_wake_up_protection() -> void:
	b._go_down()
	b._down_left = 0.05
	cb.hold_run = true
	cb.hold_move = Vector3.LEFT
	assert_true(await _wait_until(func() -> bool: return b.state == Wrestler.State.RUN, 240), "up and running")
	assert_gt(b._grace, 0.0, "still protected while only running")
	cb.press = "punch"
	assert_true(await _wait_until(func() -> bool: return b.state == Wrestler.State.STRIKE, 30), "running attack")
	assert_lte(b._grace, 0.0, "protection given up")
	assert_true(b.can_be_hit(), "attacking can be answered")


func test_strike_reactions_hold_for_hitstop_and_then_recover() -> void:
	b.receive_strike(a, Strikes.get_move("jab"))
	assert_eq(b.model.anim_player.current_animation, "hit_jab")
	await wait_physics_frames(3)
	assert_eq(b.model.anim_player.speed_scale, 0.0)
	assert_eq(a.model.anim_player.speed_scale, 0.0)
	await wait_physics_frames(7)
	assert_gt(b.model.anim_player.current_animation_position, 0.0)
	b.receive_strike(a, Strikes.get_move("punch"))
	assert_eq(b.model.anim_player.current_animation, "hit_head")
	await wait_physics_frames(38)
	assert_eq(b.state, Wrestler.State.IDLE)


func test_guard_flinches_without_dropping_the_block() -> void:
	cb.hold_block = true
	await wait_physics_frames(4)
	b.receive_strike(a, Strikes.get_move("punch"))
	assert_eq(b.model.anim_player.current_animation, "guard_hit")
	await wait_physics_frames(30)
	assert_eq(b.state, Wrestler.State.BLOCK)
	assert_eq(b.model.anim_player.current_animation, "block")
	assert_eq(b.health, Wrestler.MAX_HEALTH)


func test_falls_land_once_and_leave_the_same_recovery_window(ragdoll = use_parameters([false, true])) -> void:
	b.ragdoll_falls = ragdoll
	var landings := []
	b.landed_on_canvas.connect(func(w: Wrestler, _at, _strength, _finisher) -> void: landings.append(w.state_time))
	for move in ["dropkick", "shoulder_tackle", "clothesline"]:
		b._enter(Wrestler.State.IDLE)
		b.global_position.x = 0.5
		b.receive_strike(a, Strikes.get_move(move))
		var expected: String = {
			"dropkick": "fall_dropkick", "shoulder_tackle": "fall_tackle", "clothesline": "knockdown"
		}[move]
		assert_eq(b._anim, expected)
		if ragdoll:
			assert_true(b.model.anim_player.current_animation.begins_with("ragdoll_" + expected))
		else:
			assert_eq(b.model.anim_player.current_animation, expected)
		assert_true(await _wait_until(func() -> bool: return b.state == Wrestler.State.DOWN, 62))
		assert_eq(b.model.anim_player.current_animation, "down")
	assert_eq(landings.size(), 3)
	for time in landings:
		assert_almost_eq(time, 0.5, 0.02)


func test_low_health_changes_the_rise_and_guard_without_delaying_control() -> void:
	a.health = Wrestler.MAX_HEALTH * 0.3
	a._enter(Wrestler.State.GETUP)
	assert_eq(a.model.anim_player.current_animation, "getup_tired")
	assert_eq(a._anim_length("getup_tired"), a._anim_length("getup"))
	await wait_physics_frames(74)
	assert_eq(a.state, Wrestler.State.IDLE)
	assert_eq(a.model.anim_player.current_animation, "idle_tired")
	a.restore_health()
	await wait_physics_frames(2)
	assert_eq(a.model.anim_player.current_animation, "idle_thunder_mack")


func _check_stride(clip: String, speed: float) -> void:
	var ap := a.model.anim_player
	assert_eq(ap.current_animation, clip)
	var info: Dictionary = WrestlerModel.manifest().animations[clip]
	assert_almost_eq(ap.speed_scale * info.stride * a.model_scale() / info.length, speed, 0.001, clip)


func test_stride_follows_height_speed_and_supporting_leg() -> void:
	a.motion_id = "zip_volta"
	a.model.look = WrestlerLook.new()
	a.model.look.height = 0.88
	a.stats.speed = 5
	a.entrance_walk(a.global_position + Vector3.RIGHT, 1.9, 1.0 / 60.0)
	_check_stride("entrance_zip_volta", 1.9)
	a.entrance_pose("idle")
	assert_eq(a.model.anim_player.current_animation, "idle_zip_volta")
	assert_eq(a.model.anim_player.speed_scale, 1.0)
	ca.hold_move = Vector3.BACK * 0.5
	await wait_physics_frames(4)
	_check_stride("walk_zip_volta", a.velocity.length())
	var ap := a.model.anim_player
	ap.seek(ap.current_animation_length * 0.6, true)
	a._enter(Wrestler.State.RUN)
	_check_stride("run_zip_volta", Wrestler.RUN_SPEED * Stats.speed(a.stats))
	assert_almost_eq(ap.current_animation_position / ap.current_animation_length, 0.6, 0.001)
	a._enter(Wrestler.State.WHIPPED)
	_check_stride("run_zip_volta", Wrestler.WHIP_SPEED)
	a._enter(Wrestler.State.BLOCK)
	assert_eq(ap.speed_scale, 1.0)


func test_a_buffered_cross_survives_the_jabs_hitstop() -> void:
	ca.press = "punch"
	await wait_physics_frames(2)
	assert_eq(a._anim, "jab")
	ca.press = "punch"
	assert_true(await _wait_until(func() -> bool: return a._anim == "punch", 20), "jab chained to cross")
	await wait_physics_frames(18)
	assert_eq(b._anim, "hit_head")
