extends GutTest
## Sample the rendered pose inside the modifier signal, before Skeleton3D
## restores the source bones. Both extreme creator height orders matter.

var rigs: Array[WrestlerModel] = []
var poses := [{}, {}]


func before_each() -> void:
	rigs.clear()
	poses = [{}, {}]
	for i in 2:
		var m := WrestlerModel.new()
		add_child_autofree(m)
		rigs.append(m)
		m.anim_player.speed_scale = 0.0
		m.pair_pose.modification_processed.connect(_capture.bind(i))


func _capture(i: int) -> void:
	var sk := rigs[i].skeleton
	for bone in ["neck", "hips", "head", "upper_arm.R", "upper_arm.L", "hand.L", "hand.R", "chest", "toe.L", "toe.R", "root"]:
		poses[i][bone] = sk.to_global(sk.get_bone_global_pose(sk.find_bone(bone)).origin)


func _seek(m: WrestlerModel, clip: String, t: float) -> void:
	var ap := m.anim_player
	if ap.current_animation != clip:
		ap.play(clip, 0.0)
	ap.seek(t, true)


func _start(id: String, height: float, t: float) -> void:
	var move := Grapples.get_move(id)
	for i in 2:
		var m := rigs[i]
		m.look.height = height if i == 0 else 2.0 - height
		m.apply_look()
		var role := "a" if i == 0 else "d"
		m.pair_pose.begin(id, role, m.look.height, 2.0 - m.look.height, Transform3D.IDENTITY)
		_seek(m, move["anim_" + role], t)
	await wait_process_frames(2)


func test_mixed_height_finishers_meet_at_the_support_or_strike() -> void:
	# Centres of the relevant bones, not mesh surfaces. Allow for body thickness.
	var contacts := {
		"thunder_bomb": [1.0, "neck", "hips", 0.30],
		"riot_spiral": [0.8, "hand.R", "chest", 0.35],
		"death_knell": [1.24, "hand.L", "hips", 0.29],
		"full_bloom": [0.77, "upper_arm.L", "head", 0.29],
		"overdrive": [0.78, "hand.L", "head", 0.27],
		"hammer_fall": [0.94, "hand.R", "hips", 0.32],
		"cold_front": [0.98, "hand.R", "chest", 0.30],
		"clock_out": [0.76, "upper_arm.L", "head", 0.35],
		"last_chime": [1.1, "upper_arm.L", "head", 0.35],
		"iron_drop": [1.0, "hand.R", "neck", 0.14],
		"volt_shock": [0.4, "upper_arm.R", "head", 0.27],
		"supernova": [0.9, "neck", "chest", 0.34],
		"system_crash": [0.75, "upper_arm.R", "chest", 0.27],
		"checkmate": [0.78, "hand.L", "hips", 0.34],
		"quetzal_rana": [0.6, "hips", "neck", 0.42],
	}
	for height in [0.88, 1.12]:
		for id in contacts:
			var c: Array = contacts[id]
			await _start(id, height, c[0])
			assert_lt(poses[0][c[1]].distance_to(poses[1][c[2]]), c[3], "%s at %.2f" % [id, height])
			if id == "iron_drop":
				assert_gt(poses[1]["toe.L"].y, 0.25)
		await _start("wipeout", height, 0.98)
		assert_lt(absf(poses[0]["neck"].z - poses[1]["hips"].z), 0.26)


func test_cover_stays_in_contact_and_release_plants_both_boots() -> void:
	for height in [0.88, 1.12]:
		await _start("cover", height, 0.45)
		var neck: Vector3 = poses[0]["neck"]
		assert_between(neck.y - poses[1]["chest"].y, 0.24, 0.35)
		_seek(rigs[0], "cover_hold", 0.0)
		await wait_process_frames(2)
		assert_almost_eq(poses[0]["neck"], neck, Vector3.ONE * 0.01)
		for t in [0.2, 0.22, 0.3, 0.45, 0.55, 0.63]:
			_seek(rigs[0], "cover_release", t)
			await wait_process_frames(2)
			for toe in ["toe.L", "toe.R"]:
				assert_gt(poses[0][toe].y, 0.015)
				if t >= 0.3:
					assert_almost_eq(poses[0][toe].z, 0.17 * height, 0.02)


func test_getup_support_does_not_slide_as_the_hips_rise() -> void:
	for clip in ["getup", "getup_tired"]:
		for t in [0.65, 0.78, 0.9, 1.0]:
			_seek(rigs[0], clip, t)
			await wait_process_frames(2)
			for toe in ["toe.L", "toe.R"]:
				assert_almost_eq(poses[0][toe].z, 0.17, 0.035)


func test_pin_approach_preserves_the_old_stance_then_settles_on_the_anchor() -> void:
	var m := rigs[0]
	m.look.height = 0.88
	m.apply_look()
	var entry := Transform3D(Basis(Vector3.UP, 1.2), Vector3(0.6, 0, -0.4))
	m.pair_pose.begin("cover", "a", 0.88, 0.88, entry)
	_seek(m, "cover_a", 0.0)
	await wait_process_frames(2)
	assert_almost_eq(poses[0]["root"], entry.origin, Vector3.ONE * 0.001)
	_seek(m, "cover_a", 0.45)
	await wait_process_frames(2)
	assert_almost_eq(poses[0]["root"], Vector3.ZERO, Vector3.ONE * 0.001)


func test_apron_jab_reaches_the_lowered_head() -> void:
	for h in [0.88, 1.0, 1.12]:
		var a := rigs[0]
		var b := rigs[1]
		a.look.height = h
		b.look.height = 2.0 - h
		a.apply_look()
		b.apply_look()
		b.position.z = 0.7 * b.look.height
		_seek(b, "apron_brace", 0.24)
		await wait_process_frames(2)
		var aim := Transform3D(Basis.IDENTITY, poses[1].head)
		a.pair_pose.begin("apron_jab", "a", h, b.look.height, aim)
		_seek(a, "jab", 0.1)
		await wait_process_frames(2)
		assert_lt(poses[0]["hand.L"].distance_to(poses[1].head), 0.34, "jab at %.2f" % h)


func test_apron_suplex_supports_the_waist_during_the_vertical_hold() -> void:
	for height in [0.88, 1.0, 1.12]:
		for t in [0.7, 0.85, 1.0]:
			await _start("apron_suplex", height, t)
			for hand in ["hand.L", "hand.R"]:
				var gap: float = poses[0][hand].distance_to(poses[1].hips)
				assert_lt(gap, 0.26, "%s to hips at height %.2f and time %.2f" % [hand, height, t])


func test_clock_out_keeps_contact_in_flight_and_clears_the_mat_on_release() -> void:
	for height in [0.88, 1.12]:
		for t in [0.96, 1.07, 1.13, 1.27]:
			await _start("clock_out", height, t)
			assert_lt(poses[0]["upper_arm.L"].distance_to(poses[1]["head"]), 0.35, "height %s at %s" % [height, t])
		await _start("clock_out", height, 1.47)
		assert_gt(poses[1]["head"].y, 0.09)
