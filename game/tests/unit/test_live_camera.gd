extends GutTest

var m: Match


func before_each() -> void:
	GameState.match_entrants = [
		{"roster": 2, "control": "cpu", "slot": 0, "difficulty": 0},
		{"roster": 1, "control": "cpu", "slot": 1, "difficulty": 0},
	]
	m = load("res://match/match.tscn").instantiate()
	add_child_autofree(m)
	await wait_physics_frames(2)
	for w in m.wrestlers:
		w.controller = null


func _in_frame(point: Vector3) -> bool:
	var camera := m.camera
	var uv := camera.unproject_position(point) / camera.get_viewport().get_visible_rect().size
	return not camera.is_position_behind(point) and Rect2(0.04, 0.09, 0.92, 0.86).has_point(uv)


func test_near_barricade_and_split_levels_stay_in_frame() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	for pair in [[Vector3(4, 0, 5.7), Vector3(5.5, 0, 5.7)],
			[Vector3(-2, 0, 5.7), Vector3(2, 1.15, -2.6)],
			[Vector3(0, 0, -5.5), Vector3(1, 0, 5.5)]]:
		a.global_position = pair[0]
		b.global_position = pair[1]
		m.camera._snap()
		for w in [a, b]:
			assert_true(_in_frame(w.global_position), "feet at %s" % w.global_position)
			assert_true(_in_frame(w.global_position + Vector3.UP * 2.15), "head at %s" % w.global_position)


func test_top_rope_crossbody_keeps_the_diver_and_landing_visible() -> void:
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	a.global_position = Vector3(-2.6, Ring.canvas_height() + 1.28, 2.6)
	b.global_position = Vector3(0.3, Ring.canvas_height(), 0.4)
	a._enter(Wrestler.State.PERCH)
	m.camera._snap()
	a._start_dive("punch")
	var sk := a.model.skeleton
	var head := sk.find_bone("head")
	var frames := 0
	while a.state == Wrestler.State.DIVE and frames < 100:
		await wait_process_frames(1)
		assert_true(_in_frame(sk.to_global(sk.get_bone_global_pose(head).origin)), "head at frame %d" % frames)
		assert_true(_in_frame(b.global_position), "landing at frame %d" % frames)
		frames += 1
	assert_gt(frames, 1)


func after_each() -> void:
	Settings.reduce_shake = false
	Settings.reduce_flashes = false
	Settings.apply()


func test_tag_save_keeps_both_legal_wrestlers_and_incoming_partner_visible() -> void:
	GameState.match_entrants.append({"roster": 0, "control": "cpu", "slot": 2, "difficulty": 0})
	GameState.match_entrants.append({"roster": 3, "control": "cpu", "slot": 3, "difficulty": 0})
	var tag: Match = load("res://match/match.tscn").instantiate()
	add_child_autofree(tag)
	for w in tag.wrestlers:
		w.controller = null
	tag.wrestlers[0].global_position = Vector3(2.4, Ring.canvas_height(), 2.3)
	tag.wrestlers[1].global_position = Vector3(1.5, Ring.canvas_height(), 2.3)
	tag._update_tag_view()
	tag.camera._snap()
	assert_eq(tag.camera.targets.size(), 2)
	tag.wrestlers[2].enter_from_apron()
	tag._update_tag_view()
	assert_eq(tag.camera.targets.size(), 3)
	tag.camera._process(1.0 / 60)
	for w in tag.camera.targets:
		assert_true(tag.camera.is_position_in_frustum(w.global_position))
		assert_true(tag.camera.is_position_in_frustum(w.global_position + Vector3.UP * 2.0))


func test_reduce_shake_removes_offsets_independently_of_flashes() -> void:
	m.camera.shake(2.0)
	Settings.reduce_shake = true
	m.camera._process(0.016)
	assert_eq(m.camera.h_offset, 0.0)
	assert_eq(m.camera.v_offset, 0.0)
	assert_eq(m.camera._shake, 0.0)
	m.hud.flash()
	assert_gt(m.hud._flash.color.a, 0.0)


func test_reduce_flashes_preserves_dust_and_disables_bursts() -> void:
	Settings.reduce_flashes = true
	Settings.apply()
	m.hud.flash()
	assert_eq(m.hud._flash.color.a, 0.0)
	m.arena.crowd.pop()
	assert_false(m.arena.crowd._flashes[0].visible)
	assert_eq(m.arena.crowd._flash, 0.0)
	assert_true(m.arena.titantron._mat.get_shader_parameter("reduce_flashes"))
	var fx := HitFx.dust(m, Vector3.UP * Ring.canvas_height(), 2.0, true)
	assert_true(fx.get_child(0) is CPUParticles3D)
	assert_null(fx.get_node_or_null("Sparks"))
	assert_null(fx.get_node_or_null("Shockwave"))
	var pyro := Pyro.fire(m, Arena.stage_point(), Color.RED, "champion")
	assert_true(pyro.get_child(0) is SpotLight3D)
	m.camera.shake(1.0)
	assert_gt(m.camera._shake, 0.0)


func test_warmup_dust_has_its_own_subpixel_quad() -> void:
	var camera := Camera3D.new()
	add_child_autofree(camera)
	HitFx.prewarm(camera)
	var warm := camera.get_child(1).get_child(0) as CPUParticles3D
	var live := HitFx.dust(m, Vector3.ZERO).get_child(0) as CPUParticles3D
	assert_lt(warm.mesh.size.x, 0.001)
	assert_gt(live.mesh.size.x, 0.5)
