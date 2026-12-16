extends GutTest
## Match rules end to end: referee counts a pin to three and the pinner wins.

var m: Match


func before_each() -> void:
	GameState.match_entrants = [
		{"roster": 0, "control": "cpu", "slot": 0, "difficulty": 0},
		{"roster": 1, "control": "cpu", "slot": 1, "difficulty": 0},
	]
	m = load("res://match/match.tscn").instantiate()
	add_child_autofree(m)
	await wait_physics_frames(3)


## Whatever a test pressed or paused is let go again, even if it failed part-way.
func after_each() -> void:
	for a in ["p1_run", "p1_grapple"]:
		Input.action_release(a)
	get_tree().paused = false
	Settings.entrances = false


func test_match_uses_each_entrants_stance() -> void:
	for i in m.wrestlers.size():
		var entry := Roster.get_entry(GameState.match_entrants[i]["roster"])
		assert_eq(m.wrestlers[i].model.anim_player.current_animation, "idle_" + entry["id"])


func test_strike_bursts_follow_the_animated_head_and_chest() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	b.model.play("groggy", 0.0)
	b.model.anim_player.seek(0.25, true)
	var sk := b.model.skeleton
	var before := m.get_child_count()
	b.struck.emit(a, b, Strikes.get_move("jab"), true)
	assert_eq(m.get_child_count(), before, "a blocked strike makes no burst")
	for id in ["jab", "big_boot"]:
		var bone := "head" if id == "jab" else "chest"
		var joint := sk.to_global(sk.get_bone_global_pose(sk.find_bone(bone)).origin)
		b.struck.emit(a, b, Strikes.get_move(id), false)
		var burst := m.get_child(-1) as HitFx
		var spray := burst.get_child(0) as CPUParticles3D
		var offset := burst.global_position - joint
		assert_gt(offset.y, 0.04, bone)
		assert_lt(offset.length(), 0.22, bone)
		assert_gt(offset.dot(b.flat_dir_to(a)), 0.05, "burst starts on the struck side")
		assert_gt(spray.direction.dot(a.flat_dir_to(b)), 0.4, "spray follows the blow")


func test_ground_hit_bursts_stay_near_the_canvas() -> void:
	var b := m.wrestlers[1]
	b._go_down(30.0)
	b.model.play("down", 0.0)
	b.model.anim_player.seek(0.25, true)
	b.receive_ground_hit(m.wrestlers[0], 6.0)
	var burst := m.get_child(-1) as HitFx
	assert_lt(burst.global_position.distance_to(b.body_center()), 0.16)


func test_three_count_wins_the_match() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	a.global_position = Vector3(0, Ring.canvas_height(), 0)
	b.global_position = Vector3(0.6, Ring.canvas_height(), 0)
	b.infinite_health = false
	b.health = 0.0
	b._go_down(30.0)
	await wait_physics_frames(2)
	a._start_paired("cover", b)
	var counts: Array[int] = []
	m.referee.counted.connect(func(n: int) -> void: counts.append(n))
	for i in 600:
		await wait_physics_frames(1)
		if m.winner:
			break
	assert_eq(counts, [1, 2, 3] as Array[int])
	assert_eq(m.hud.meters.count, 3)
	assert_same(m.hud.meters.pinned, b, "hold the third count through the bell")
	assert_eq(m.winner, a)
	assert_eq(a.state, Wrestler.State.CELEBRATE)


func test_pin_near_ropes_is_broken() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	var edge := float(Ring.spec()["post_half"]) - Wrestler.ROPE_MARGIN
	b.global_position = Vector3(edge, Ring.canvas_height(), 0)
	b.rotation.y = -PI / 2      # head toward the ropes
	b.health = 0.0
	b.infinite_health = false
	b._go_down(30.0)
	a.global_position = Vector3(edge - 1.0, Ring.canvas_height(), 0)
	await wait_physics_frames(2)
	a._start_paired("cover", b)
	for i in 400:
		await wait_physics_frames(1)
		if b.state == Wrestler.State.KICKOUT or m.winner:
			break
	assert_null(m.winner, "no win from a pin under the ropes")
	assert_eq(b.state, Wrestler.State.KICKOUT)


func _wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await wait_physics_frames(1)
	return cond.call()


## Pausing the match mid-entrance must freeze the walk in place (posing, aisle walk and
## ring entry), resume must continue it, and pause menu input must not skip it (issue #18).
func test_entrance_freezes_while_paused() -> void:
	# a real entrance: difficulty 0 CPUs are dummies (no entrance), and headless runs
	# start with entrances switched off
	GameState.match_entrants = [
		{"roster": 0, "control": "cpu", "slot": 0, "difficulty": 1},
		{"roster": 1, "control": "cpu", "slot": 1, "difficulty": 1},
	]
	var saved := Settings.entrances
	Settings.entrances = true
	var mm: Match = load("res://match/match.tscn").instantiate()
	add_child_autofree(mm)
	await wait_physics_frames(1)
	var w: Wrestler = mm.wrestlers[1]      # the challenger's side comes out first
	var p2: Wrestler = mm.wrestlers[0]
	var ent: Entrance = null
	for c in mm.get_children():
		if c is Entrance:
			ent = c
	assert_not_null(ent, "the match starts with an entrance")
	if ent == null:
		Settings.entrances = saved
		return
	# pose: pausing must not burn the pose timer (a 3 s pause is longer than it)
	assert_true(await _wait_until(func() -> bool: return w.global_position.y > 0.5, 240), "on stage")
	mm._toggle_pause()
	assert_true(get_tree().paused)
	await wait_physics_frames(180)
	assert_true(w.global_position.z <= -12.0, "the pose does not advance while paused: z=%.2f" % w.global_position.z)
	assert_false(ent._skipped, "pausing and the pause menu do not skip the entrance")
	mm._toggle_pause()
	# aisle walk: the walk stops exactly where it is and resumes afterwards
	assert_true(await _wait_until(func() -> bool: return w.global_position.z > -11.6, 900), "walking down")
	var p0: Vector3 = w.global_position
	mm._toggle_pause()
	await wait_physics_frames(120)
	assert_eq(w.global_position, p0, "the walk is frozen while paused")
	mm._toggle_pause()
	assert_true(await _wait_until(func() -> bool: return w.global_position != p0, 300), "the walk resumes")
	# ring entry: the roll-in holds and the next side stays backstage while paused
	assert_true(await _wait_until(func() -> bool: return w.state == Wrestler.State.ENTER_RING, 900), "rolling in")
	var q0: Vector3 = w.global_position
	mm._toggle_pause()
	await wait_physics_frames(150)
	assert_eq(w.state, Wrestler.State.ENTER_RING, "the roll-in holds while paused")
	assert_eq(w.global_position, q0, "the roll-in position is frozen while paused")
	assert_lt(p2.global_position.z, -15.0, "the next side is still backstage")
	mm._toggle_pause()
	assert_true(await _wait_until(func() -> bool: return w.state == Wrestler.State.IDLE, 600), "the roll-in finishes")
	assert_true(await _wait_until(func() -> bool: return not mm.intro, 1500), "the whole entrance finishes after the pauses")
	if get_tree().paused:
		mm._toggle_pause()
	Settings.entrances = saved


func test_referee_keeps_a_few_paces_from_the_action_anywhere() -> void:
	# he used to stand by the back rope and stay there when the wrestlers came to him
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	var h := Ring.canvas_height()
	for spot in [Vector3(0, h, -2.0), Vector3(2.0, h, -2.0), Vector3(-2.0, h, 0.5), Vector3(0, h, 2.0), Vector3(0, h, 0)]:
		a.global_position = spot + Vector3(-0.5, 0, 0)
		b.global_position = spot + Vector3(0.5, 0, 0)
		await wait_physics_frames(300)
		for w in [a, b]:
			var d := Vector2(m.referee.global_position.x - w.global_position.x, m.referee.global_position.z - w.global_position.z).length()
			assert_gt(d, 1.8, "action at %s: ref %.1f m from %s" % [spot, d, w.display_name])


func test_referee_stands_still_at_the_ropes_during_a_count_out() -> void:
	var b := m.wrestlers[1]
	b.global_position = Vector3(Ring.canvas_half() + 1.0, 0.02, 0.5)
	b.outside = true
	b.infinite_health = false
	b.health = 0.0
	b._go_down(30.0)
	m.referee.watch_outside(b)
	var last := Vector3.INF
	var still := 0
	for i in 600:
		still = still + 1 if m.referee.global_position.is_equal_approx(last) else 0
		last = m.referee.global_position
		if still >= 20:
			break
		await wait_physics_frames(1)
	assert_gte(still, 20, "the referee reached the ropes")
	assert_eq(m.referee.mode, Referee.Mode.WATCH_OUTSIDE)
	assert_eq(m.referee._anim, "idle", "and stands there, not walking on the spot")


## Count-out time passes one physics step at a time here, straight through Match._count_out,
## so the test (not the frame rate) decides how long someone is outside.
func _outside_for(seconds: float) -> void:
	var step := 1.0 / 64.0      # exact in binary, so whole seconds add up exactly
	var t := 0.0
	while t < seconds - 0.0001:
		m._count_out(step)
		t += step


func test_getting_back_in_before_the_first_count_resets_it() -> void:
	var b := m.wrestlers[1]
	b.outside = true
	_outside_for(0.75)
	assert_eq(m.referee.mode, Referee.Mode.WATCH_OUTSIDE, "the referee went to watch")
	assert_eq(m.outside_count(), 0)
	b.outside = false
	m._count_out(1.0 / 64.0)
	assert_eq(m.referee.mode, Referee.Mode.FOLLOW, "and goes back to the action once he's in")
	b.outside = true
	_outside_for(0.5)
	assert_eq(m.outside_count(), 0, "the next trip out starts from a whole second away")
	_outside_for(0.5)
	assert_eq(m.outside_count(), 1)


func test_getting_back_in_after_the_count_started_resets_it() -> void:
	var b := m.wrestlers[1]
	b.outside = true
	_outside_for(2.5)
	assert_eq(m.outside_count(), 2)
	b.outside = false
	m._count_out(1.0 / 64.0)
	assert_eq(m.outside_count(), 0)
	assert_eq(m.hud._count_label.text, "", "the count leaves the screen")
	assert_eq(m.referee.mode, Referee.Mode.FOLLOW)
	b.outside = true
	_outside_for(0.75)
	assert_eq(m.outside_count(), 0, "no half-second carried over")
	_outside_for(0.25)
	assert_eq(m.outside_count(), 1)


func _pad_b() -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = JOY_BUTTON_B
	ev.pressed = true
	return ev


func test_the_button_that_closes_the_pause_menu_is_not_a_move() -> void:
	# pad B backs out of menus and is also "run"
	var w := m.wrestlers[0]
	w.controller = PlayerController.new(0)
	m._toggle_pause()
	assert_true(get_tree().paused)
	Input.action_press("p1_run")
	m._unhandled_input(_pad_b())
	assert_false(get_tree().paused, "B closes the pause menu")
	for i in 20:
		await wait_physics_frames(1)
		assert_ne(w.state, Wrestler.State.RUN, "and the wrestler does not sprint off")
	# let go and press again: now it is the run button
	Input.action_release("p1_run")
	await wait_physics_frames(2)
	Input.action_press("p1_run")
	await wait_physics_frames(3)
	assert_eq(w.state, Wrestler.State.RUN)
	Input.action_release("p1_run")


func test_cpu_drops_the_chair_when_the_opponent_is_down() -> void:
	var w := m.wrestlers[0]
	var t := m.wrestlers[1]
	var cpu := CpuController.new(1)
	t.infinite_health = false
	t.health = 0.0
	t._go_down(30.0)
	w.held_item = m.chairs[0]
	cpu._think = 0.5        # still thinking about its last decision when it gets here
	var asked := false
	for i in 120:           # two seconds of decisions
		cpu.update(w, 1.0 / 60.0)
		asked = asked or cpu.grapple
	w.held_item = null
	assert_true(asked, "it lets go of the chair to get on with the ground game")


func test_two_count_and_clean_kickout_have_distinct_reactions() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	m._on_pin_started(a, b)
	m.referee.count = 2
	var gasp := AudioDirector._reactions[AudioDirector._next_reaction]
	m._on_count(2)
	assert_eq(gasp.stream, AudioDirector._streams["crowd_gasp"])
	var roar := AudioDirector._reactions[AudioDirector._next_reaction]
	m._on_kicked_out(b)
	assert_eq(roar.stream, AudioDirector._streams["crowd_nearfall"])
	m._on_pin_started(a, b)
	m.referee.count = 2
	m._on_pin_saved(a, b)
	var next := AudioDirector._next_reaction
	m._on_kicked_out(b)
	assert_eq(AudioDirector._next_reaction, next, "a save has already played its own reaction")


func test_chant_waits_for_heat_and_does_not_repeat_each_tick() -> void:
	m._chant_wait = 0.0
	var next := AudioDirector._next_reaction
	await wait_physics_frames(3)
	assert_eq(AudioDirector._next_reaction, next)
	m.excite(1.0)
	await wait_physics_frames(6)
	assert_eq(AudioDirector._reactions[next].stream, AudioDirector._streams["crowd_chant"])
	assert_eq(AudioDirector._next_reaction, (next + 1) % AudioDirector._reactions.size())


func test_victory_uses_the_actual_winners_theme() -> void:
	m._finish(m.wrestlers[1], m.wrestlers[0], "COUNT-OUT")
	await wait_for_signal(m.match_ended, 2.0)
	assert_eq(AudioDirector.music_playing(), "victory_zip")
	assert_eq(AudioDirector._music[AudioDirector._music_on].stream.loop_mode, AudioStreamWAV.LOOP_DISABLED)


func test_strikes_use_short_directional_sparks_and_pause_with_the_match() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	b.struck.emit(a, b, Strikes.get_move("jab"), false)
	var burst := m.get_child(-1) as HitFx
	var sparks := burst.get_node_or_null("Sparks") as MeshInstance3D
	assert_not_null(sparks)
	if not sparks:
		return
	assert_gt(sparks.global_basis.x.normalized().dot(a.flat_dir_to(b)), 0.99)
	var spray := burst.get_child(0) as CPUParticles3D
	assert_not_null(spray.color_ramp, "droplets fade instead of blinking off")
	m._toggle_pause()
	await wait_process_frames(42)
	assert_true(is_instance_valid(burst), "pausing cannot consume the hit")
	m._toggle_pause()
	await wait_seconds(0.8)
	assert_false(is_instance_valid(burst))


func test_standing_grapples_do_not_kick_up_canvas_dust() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	var before := m.get_child_count()
	b._take_move_damage(a, Grapples.get_move("chop"))
	assert_eq(m.get_child_count() - before, 1, "only the contact burst")


func test_finisher_hits_the_landing_point_and_shakes_the_near_ropes() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	var mv := Grapples.get_move("thunder_bomb")
	var land := Transform3D(Basis.IDENTITY, Vector3(0, Ring.canvas_height(), 2.2))
	a._anchor = land * Grapples.root_xform(mv.root_end_d, b.model_scale()).affine_inverse()
	b._take_move_damage(a, mv)
	var fx := m.get_child(-1) as HitFx
	assert_lt(fx.position.distance_to(land.origin), 0.6, "landing, not shared grapple anchor")
	assert_not_null(fx.get_node_or_null("Shockwave"))
	var near := m.ring.ropes.ropes[0]
	var far := m.ring.ropes.ropes[2]
	assert_gt(near.velocity.length(), far.velocity.length())
	assert_gt(far.velocity.length(), 0.0, "a finisher travels across the ring")


func test_toss_to_the_floor_does_not_shake_the_canvas() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	var mv := Grapples.get_move("rope_toss")
	var land := Transform3D(Basis.IDENTITY, Vector3(0, 0, 4.7))
	a._anchor = land * Grapples.root_xform(mv.root_end_d, b.model_scale()).affine_inverse()
	b._take_move_damage(a, mv)
	var fx := m.get_child(-1) as HitFx
	assert_lt(fx.global_position.y, 0.1)
	assert_gt(fx.global_position.z, Ring.canvas_half())
	assert_null(fx.get_node_or_null("Shockwave"))
	for rope in m.ring.ropes.ropes:
		assert_eq(rope.velocity, Vector3.ZERO)


func test_turnbuckle_impact_kicks_both_adjoining_sides_without_floor_dust() -> void:
	var b := m.wrestlers[1]
	b.global_position = b._corner_spot(0)
	b._corner = 0
	b._enter(Wrestler.State.WHIPPED)
	b._st_whipped(1.0 / 60.0)
	assert_eq(b.state, Wrestler.State.CORNER_HIT)
	var fx := m.get_child(-1) as HitFx
	assert_gt(fx.position.y, Ring.canvas_height() + 0.8)
	for r in m.ring.ropes.ropes:
		if r.level == 1:
			assert_eq(r.velocity.length() > 0.0, r.side in [0, 3])


func test_finisher_wave_starts_on_contact_and_uses_the_attackers_colour() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	a.global_position = Vector3(-0.45, Ring.canvas_height(), 0)
	b.global_position = Vector3(0.45, Ring.canvas_height(), 0)
	a.rotation.y = PI / 2
	var contacts := []
	b.landed_on_canvas.connect(func(_w, _at, _strength, finisher):
		contacts.append(finisher)
		var wave := m.get_child(-1).get_node_or_null("Shockwave") as MeshInstance3D
		assert_not_null(wave)
		if wave:
			assert_eq(wave.get_instance_shader_parameter("accent"), Roster.get_entry(0).color)
		assert_gt(m.hud._flash.color.a, 0.0))
	a._start_finisher(b)
	for i in 240:
		if not contacts.is_empty():
			break
		assert_eq(m.hud._flash.color.a, 0.0, "no flash before the landing")
		await wait_physics_frames(1)
	assert_eq(contacts, [true])
	await wait_seconds(0.9)
	assert_eq(contacts.size(), 1)
	assert_eq(m.hud._flash.color.a, 0.0)


func test_pin_panel_tracks_the_defender_and_resets_on_a_save() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	var hud := m.hud
	m._on_pin_started(a, b)
	assert_same(hud.meters.pinned, b)
	assert_false(hud._help.visible)
	m._on_count(1)
	m._on_count(2)
	hud.show_kickout(b, 0.75)
	assert_eq(hud.meters.count, 2)
	assert_eq(hud.meters.progress, 0.75)
	m._on_pin_saved(a, b)
	m._on_kicked_out(b)
	assert_null(hud.meters.pinned)
	assert_true(hud._help.visible)
	m._on_pin_started(b, a)
	assert_same(hud.meters.pinned, a)
	assert_eq(hud.meters.count, 0)
	assert_eq(hud.meters.progress, 0.0)


func test_health_trail_and_special_countdown_follow_the_same_wrestler() -> void:
	var a := m.wrestlers[0]
	var f := m.hud.meters.fighters[a]
	a.health = 30
	a.special_left = 9.5
	await wait_process_frames(2)
	assert_eq(f.health, 0.3)
	assert_gt(f.lag, f.health)
	assert_eq(f.seconds, 10)
	assert_almost_eq(f.power, a.special_left / Wrestler.SPECIAL_TIME, 0.01)
	a.special_left = 0
	a.momentum = 45
	await wait_process_frames(2)
	assert_eq(f.seconds, 0)
	assert_eq(f.power, 0.45)


func test_cpu_skips_a_cover_that_would_immediately_break() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	b._go_down(30.0)
	b.health = 0.0
	b.rotation.y = -PI / 2
	for x in [0.0, b._rope_limit() - 0.3]:
		b.position = Vector3(x, Ring.canvas_height(), 0)
		a.position = b.position + Vector3.LEFT * 0.6
		var pins := 0
		for seed_value in range(1, 21):
			var cpu := CpuController.new(3, seed_value)
			cpu._ground_game(a, b)
			if cpu.block_pressed:
				pins += 1
		if x == 0.0:
			assert_gt(pins, 0)
		else:
			assert_eq(pins, 0, "head under the ropes")
