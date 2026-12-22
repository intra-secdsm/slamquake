extends GutTest
## Arena, crowd, music, entrances and the instant replay.

var m: Match


func before_each() -> void:
	GameState.rules = "nodq"
	GameState.match_entrants = [
		{"roster": 0, "control": "cpu", "slot": 0, "difficulty": 2},
		{"roster": 2, "control": "cpu", "slot": 1, "difficulty": 2},
	]


## Whatever a test pressed or paused is let go again, even if it failed part-way.
func after_each() -> void:
	for a in ["p1_run", "p1_grapple"]:
		Input.action_release(a)
	get_tree().paused = false
	Settings.entrances = false
	Settings.replays = false        # as every headless run starts


func _start_match() -> void:
	m = load("res://match/match.tscn").instantiate()
	add_child_autofree(m)
	await wait_physics_frames(2)


func test_crowd_fills_the_stands() -> void:
	await _start_match()
	assert_gt(m.arena.crowd.fan_count, 1500)
	m.excite(0.5)
	assert_gt(m.arena.heat, 0.7)
	m.arena.heat = 2.0
	assert_eq(m.arena.heat, 1.0, "heat is clamped")


func test_crowd_figures_face_outward() -> void:
	var crowd := Crowd.new()
	add_child_autofree(crowd)
	for who: String in Crowd.FIGURES:
		for size in ["near", "mid", "far", "tiny"]:
			var mesh: Mesh = Crowd._meshes["fan_%s_%s" % [who, size]]
			var arrays := mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var total := 0.0
			var wrong := 0.0
			for i in range(0, index.size(), 3):
				var a := verts[index[i]]
				var area := (verts[index[i + 2]] - a).cross(verts[index[i + 1]] - a)
				var shading := normals[index[i]] + normals[index[i + 1]] + normals[index[i + 2]]
				total += area.length()
				if area.dot(shading) < 0.0:
					wrong += area.length()
			assert_lt(wrong / total, 0.03, "%s %s is shaded on the side that shows" % [who, size])
			var bounds := mesh.get_aabb()
			assert_between(bounds.size.y, 1.7, 2.2, "%s %s is as tall as a person" % [who, size])
			assert_almost_eq(bounds.position.y, 0.0, 0.03, "%s %s stands on the floor" % [who, size])


func test_crowd_movements_fit_their_texture() -> void:
	var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Crowd.MOVES))
	assert_eq(Crowd.MOTION.get_width(), moves.bones.size() * 3)
	var rows := 0
	for clip: Dictionary in moves.clips:
		assert_eq(int(clip.start), rows, clip.name)
		rows += int(clip.frames) + 1
	assert_eq(Crowd.MOTION.get_height(), rows)
	assert_lte(moves.clips.size(), 24, "the shader has room for the clips")


func test_low_graphics_uses_smaller_fans() -> void:
	var crowd := Crowd.new()
	add_child_autofree(crowd)
	var triangles := func() -> int:
		var total := 0
		for group: Dictionary in crowd._groups:
			var mm: MultiMesh = group.node.multimesh
			total += mm.instance_count * mm.mesh.surface_get_array_index_len(0) / 3
		return total
	var high: int = triangles.call()
	Settings.high_quality = false
	Settings.changed.emit()
	assert_lt(triangles.call(), high / 3)
	Settings.high_quality = true
	Settings.changed.emit()
	assert_eq(triangles.call(), high)


func test_low_graphics_dresses_wrestlers_in_lighter_meshes() -> void:
	var triangles := func(parts: Dictionary) -> int:
		return parts.values().reduce(func(sum: int, mesh: Mesh) -> int: return sum + mesh.surface_get_array_index_len(0) / 3, 0)
	var worn: Array[Dictionary] = []
	for high in [true, false]:
		Settings.high_quality = high
		var model := WrestlerModel.new()
		add_child_autofree(model)
		worn.append({})
		for part: MeshInstance3D in model.skeleton.find_children("*", "MeshInstance3D", true, false):
			if part.mesh and part.mesh.resource_path.begins_with(WrestlerModel.BODY.get_basename()):
				worn[-1][String(part.name)] = part.mesh
	Settings.high_quality = true
	assert_eq(worn[0].keys(), worn[1].keys())
	assert_lt(triangles.call(worn[1]), triangles.call(worn[0]) / 3)
	for part: String in worn[0]:
		var shapes := func(mesh: ArrayMesh) -> Array: return range(mesh.get_blend_shape_count()).map(mesh.get_blend_shape_name)
		assert_eq(shapes.call(worn[0][part]), shapes.call(worn[1][part]), "%s takes the same builds and faces" % part)
		var full: AABB = worn[0][part].get_aabb()
		var light: AABB = worn[1][part].get_aabb()
		if part != "lashes":
			assert_lt((full.size - light.size).length(), 0.006, "%s has the same size" % part)


func test_wrestlers_change_meshes_with_the_graphics_option_and_nothing_else() -> void:
	var model: WrestlerModel = add_child_autofree(WrestlerModel.new())
	model.look = Roster.get_entry(Roster.find("otis_graves")).look
	model.set_belt(1)
	var pose := WrestlerActing.Sample.new()
	pose.face = Vector3(0.7, 0.5, 0.8)
	model.show_acting(pose)
	model.set_physics_process(false)
	var parts := model.skeleton.find_children("*", "MeshInstance3D", true, false)
	var meshes := func() -> Array: return parts.map(func(part: MeshInstance3D) -> Mesh: return part.mesh)
	var shapes := func() -> Array:
		return parts.map(func(part: MeshInstance3D) -> Array:
			return [part.name, part.visible] + range(part.get_blend_shape_count()).map(part.get_blend_shape_value))
	var full: Array = meshes.call()
	var shown: Array = shapes.call()
	Settings.high_quality = false
	Settings.changed.emit()
	var light: Array = meshes.call()
	assert_eq(shapes.call(), shown, "same build, face, clothes and expression")
	for i in parts.size():
		var from_body := (full[i] as Mesh).resource_path.begins_with(WrestlerModel.BODY.get_basename())
		assert_eq(light[i] != full[i], from_body, parts[i].name)
	Settings.high_quality = true
	Settings.changed.emit()
	assert_eq(meshes.call(), full)
	assert_eq(shapes.call(), shown)


func test_each_sign_has_a_fan_with_matching_motion() -> void:
	var crowd := Crowd.new()
	add_child_autofree(crowd)
	var buffers := crowd._instances(crowd._seat_positions())
	var fans := buffers[0]
	var signs := buffers[1]
	var holders := PackedFloat32Array()
	for i in range(0, fans.size(), Crowd.INSTANCE_STRIDE):
		if fans[i + 15] >= 1.0:
			holders.append_array(fans.slice(i, i + 12))
			holders.append(fans[i + 15])
	var boards := PackedFloat32Array()
	for i in range(0, signs.size(), Crowd.INSTANCE_STRIDE):
		boards.append_array(signs.slice(i, i + 12))
		boards.append(signs[i + 15])
	assert_gt(signs.size(), 0)
	assert_eq(holders, boards)
	var signs_mesh: MultiMesh = crowd.get_node("Signs").multimesh
	assert_eq(signs_mesh.instance_count * Crowd.INSTANCE_STRIDE, signs.size())


func test_low_graphics_drops_haze_and_ssao() -> void:
	await _start_match()
	var env: Environment = (m.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	assert_true(env.volumetric_fog_enabled and env.ssao_enabled and env.ssr_enabled)
	Settings.high_quality = false
	Settings.apply()
	assert_false(env.volumetric_fog_enabled or env.ssao_enabled or env.ssr_enabled, "low quality turns them off at once")
	Settings.high_quality = true
	Settings.apply()
	assert_true(env.volumetric_fog_enabled and env.ssao_enabled and env.ssr_enabled)


func test_the_lights_over_the_ring_leave_the_house_dark() -> void:
	await _start_match()
	var lights := m.lighting
	for light: Light3D in [lights._key, lights._kick] + lights._rims:
		assert_eq(light.light_cull_mask & Arena.HOUSE_LAYER, 0)
		assert_ne(light.light_cull_mask & 1, 0)
	assert_eq(lights._spill.light_cull_mask, Arena.HOUSE_LAYER)
	for mesh: VisualInstance3D in m.arena.crowd.find_children("*", "MultiMeshInstance3D", true, false):
		assert_eq(mesh.layers, Arena.HOUSE_LAYER, mesh.name)
	for venue in Venues.NAMES:
		var arena := Arena.new(venue)
		add_child_autofree(arena)
		assert_eq((arena.find_child("arena", true, false) as VisualInstance3D).layers, Arena.HOUSE_LAYER, venue)
		assert_eq((arena.find_child("floor", true, false) as VisualInstance3D).layers, 1, venue)
	for w in m.wrestlers:
		for mesh: VisualInstance3D in w.find_children("*", "MeshInstance3D", true, false):
			assert_eq(mesh.layers & 1, 1, mesh.name)


func test_the_boards_turn_gold_for_the_winner_and_back() -> void:
	var arena := Arena.new("tv")
	add_child_autofree(arena)
	var board: ShaderMaterial = arena._live.keys().filter(func(mat: ShaderMaterial) -> bool: return mat.resource_name == "led_board")[0]
	assert_eq(board.get_shader_parameter("colour_a"), Venues.COLORS.tv[0])
	arena.gold = 1.0
	assert_true((board.get_shader_parameter("colour_a") as Color).is_equal_approx(Arena.GOLD))
	assert_true((board.get_shader_parameter("colour_b") as Color).is_equal_approx(Arena.GOLD))
	arena.gold = 0.0
	assert_true((board.get_shader_parameter("colour_a") as Color).is_equal_approx(Venues.COLORS.tv[0]))
	assert_true((board.get_shader_parameter("colour_b") as Color).is_equal_approx(Venues.COLORS.tv[1]))


func test_hit_effects_share_their_meshes() -> void:
	await _start_match()
	var a := HitFx.spawn(m, Vector3.ZERO, true)
	var b := HitFx.spawn(m, Vector3.ZERO, false)
	var mesh := func(fx: HitFx) -> Mesh: return (fx.get_child(0) as CPUParticles3D).mesh
	assert_same(mesh.call(a), mesh.call(b), "one spray mesh for every hit (new ones stalled the renderer)")
	assert_same(mesh.call(HitFx.dust(m, Vector3.ZERO)), mesh.call(HitFx.dust(m, Vector3.ZERO)))


func test_every_roster_theme_exists() -> void:
	for e in Roster.all():
		assert_true(ResourceLoader.exists("res://assets/audio/music/%s.wav" % e["theme"]), e["theme"])
	assert_true(ResourceLoader.exists("res://assets/audio/music/theme_menu.wav"))
	assert_true(ResourceLoader.exists("res://assets/audio/music/victory.wav"))


func test_entrances_end_with_everyone_in_place() -> void:
	GameState.match_entrants.append({"roster": 1, "control": "cpu", "slot": 2, "difficulty": 2, "team": 0})
	GameState.match_entrants.append({"roster": 0, "control": "cpu", "slot": 3, "difficulty": 2, "team": 1})
	Settings.entrances = true
	await _start_match()
	Settings.entrances = false
	assert_true(m.intro, "entrances are playing")
	assert_eq(m.wrestlers[0].state, Wrestler.State.ENTRANCE)
	var ent: Entrance = m.find_children("*", "Entrance", false, false)[0]
	watch_signals(ent)
	await wait_seconds(0.5)
	ent._skipped = true                   # same as a player pressing a button
	await wait_seconds(0.3)
	assert_signal_emitted(ent, "finished")
	assert_false(m.intro, "the match has started")
	for w in m.wrestlers:
		if w.legal:
			assert_eq(w.state, Wrestler.State.IDLE)
			assert_false(Ring.is_outside(w.global_position), "%s in the ring" % w.display_name)
		else:
			assert_eq(w.state, Wrestler.State.APRON)


func test_replay_records_and_restores() -> void:
	Settings.replays = true
	await _start_match()
	var w := m.wrestlers[0]
	# nobody moves on their own, so the opponent can't nudge w once the present is restored
	for x in m.wrestlers:
		x.controller = null
	await wait_physics_frames(30)
	m.replay.mark("test")
	var before := w.global_position
	await wait_physics_frames(30)
	w.global_position += Vector3(1.0, 0, 0)
	await wait_physics_frames(5)
	assert_between(m.replay.frames_since("test"), 34, 37)
	var end_pos := w.global_position
	m.replay.play(m.replay.frames_since("test") + 5, 20, [w, m.wrestlers[1]])
	await wait_physics_frames(3)
	assert_almost_eq(w.global_position.x, before.x, 0.3, "showing the past")
	await wait_for_signal(m.replay.done, 5.0)
	assert_almost_eq(w.global_position.x, end_pos.x, 0.01, "back to the present")
	assert_true(w.is_physics_processing())


func test_replay_uses_recorded_partner_fit_and_restores_current_cover() -> void:
	Settings.replays = true
	await _start_match()
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	for w in m.wrestlers:
		w.controller = null
	a._start_paired("iron_drop", b)
	await wait_physics_frames(45)
	var recorded := b.model.pair_pose.contact
	a._start_paired("cover", b)
	var live := b.model.pair_pose.contact
	assert_not_same(recorded, live)
	m.replay.play(12, 8, [a, b])
	await wait_process_frames(2)
	assert_same(b.model.pair_pose.contact, recorded)
	await wait_for_signal(m.replay.done, 3.0)
	assert_same(b.model.pair_pose.contact, live)


func test_nothing_is_recorded_while_replays_are_off() -> void:
	assert_false(Settings.replays, "headless runs have replays off")
	await _start_match()
	await wait_physics_frames(10)
	assert_eq(m.replay._buf.size(), 0, "no snapshots kept")
	m.replay.mark("pin")
	await wait_physics_frames(2)
	assert_eq(m.replay.frames_since("pin"), -1, "so there's nothing to play back")
	# switched on mid-match (the option is in the menus) it starts taping...
	Settings.replays = true
	await wait_physics_frames(10)
	assert_between(m.replay._buf.size(), 9, 11)
	# ...and switched off again it lets the tape go
	Settings.replays = false
	await wait_physics_frames(2)
	assert_eq(m.replay._buf.size(), 0)


func test_a_pinfall_replay_plays_and_hands_back_the_live_match() -> void:
	Settings.replays = true
	await _start_match()
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	for x in m.wrestlers:
		x.controller = null
	a.global_position = Vector3(0, Ring.canvas_height(), 0)
	b.global_position = Vector3(0.6, Ring.canvas_height(), 0)
	b.infinite_health = false
	b.health = 0.0
	b._go_down(30.0)
	await wait_physics_frames(2)
	a._start_paired("cover", b)
	var played := [false]
	m.replay.done.connect(func() -> void: played[0] = true)
	# the last live positions before the tape rolls
	var live := {}
	for i in 1200:
		if not m.replay.recording:
			break
		for n: Node3D in m.replay._tracked:
			live[n] = n.global_position
		await wait_physics_frames(1)
	assert_false(m.replay.recording, "the finish went to the replay")
	assert_eq(m.finish_reason, "PINFALL")
	await wait_for_signal(m.match_ended, 20.0)
	assert_true(played[0], "the replay played to the end")
	assert_not_null(m.closing_shot)
	assert_same(get_viewport().get_camera_3d(), m.closing_shot._camera)
	assert_eq(m.closing_shot.portraits[0].belt_kind(), 0)
	for n: Node3D in m.replay._tracked:
		assert_almost_eq(n.global_position, live[n], Vector3.ONE * 0.1, "%s is back where it was" % n.name)
		assert_true(n.is_physics_processing(), "%s is live again" % n.name)
		assert_ne(m.replay._model(n).anim_player.speed_scale, 0.0, "%s is animating again" % n.name)


func test_a_crowd_pop_keeps_its_burst_of_camera_flashes() -> void:
	await _start_match()
	var crowd := m.arena.crowd
	m.arena.heat = 0.3
	m.excite(0.1, 1.0)
	assert_eq(crowd._flashes[0].amount_ratio, 1.0)
	await wait_process_frames(3)     # the match sets the crowd's excitement every frame
	assert_gt(crowd._flash, 0.0, "the pop is still going")
	assert_eq(crowd._flashes[0].amount_ratio, 1.0, "and so are the flashes")
	crowd._flash = 0.01
	await wait_process_frames(3)
	assert_lt(crowd._flashes[0].amount_ratio, 1.0, "back to the usual level once it is over")


func test_two_count_quiets_cameras_then_a_late_kickout_lifts_the_stands() -> void:
	await _start_match()
	var crowd := m.arena.crowd
	var defender := m.wrestlers[1]
	m._on_pin_started(m.wrestlers[0], defender)
	m._on_count(1)
	assert_eq(crowd._reaction, Crowd.Reaction.NONE)
	m.referee.count = 2
	m._on_count(2)
	m.arena.heat = 0.9
	crowd._process(0.2)
	assert_false(crowd._flashes[0].is_visible_in_tree())
	assert_eq(crowd._pose, Vector3.RIGHT)
	m._on_kicked_out(defender)
	crowd._process(0.2)
	assert_eq(crowd._pose, Vector3.UP)
	assert_true(crowd._flashes[0].is_visible_in_tree())
	assert_eq(crowd._flashes[0].amount_ratio, 1.0)
	assert_eq(crowd._fan_mat.get_shader_parameter("reaction"), crowd._sign_mat.get_shader_parameter("reaction"))
	crowd._process(2.0)
	assert_eq(crowd._fan_mat.get_shader_parameter("reaction"), Vector4.ZERO)
	assert_eq(crowd._reaction, Crowd.Reaction.NONE)


func test_tag_save_interrupts_the_gasp_without_a_kickout_roar() -> void:
	await _start_match()
	m._on_pin_started(m.wrestlers[0], m.wrestlers[1])
	m.referee.count = 2
	m._on_count(2)
	m._on_pin_saved(m.wrestlers[1], m.wrestlers[0])
	m._on_kicked_out(m.wrestlers[1])
	assert_eq(m.arena.crowd._reaction, Crowd.Reaction.NONE)
	assert_true(m.arena.crowd._flashes[0].is_visible_in_tree())


func test_championship_wave_starts_with_fanfare_and_returns_to_ambient() -> void:
	await _start_match()
	var card := GameState.career_card
	GameState.career_card = {"title": "world"}
	var crowd := m.arena.crowd
	m._finish(m.wrestlers[0], m.wrestlers[1])
	assert_eq(crowd._reaction, Crowd.Reaction.NONE)
	await wait_for_signal(m.match_ended, 2.0)
	GameState.career_card = card
	assert_eq(crowd._reaction, Crowd.Reaction.TITLE)
	crowd._process(0.7)
	assert_gt(crowd._pose.z, 0.9)
	assert_lt(crowd._flashes[0].amount_ratio, 0.5)
	crowd._process(0.8)
	assert_gt(crowd._flashes[0].amount_ratio, 0.9)
	crowd._process(2.0)
	assert_eq(crowd._sign_mat.get_shader_parameter("reaction"), Vector4.ZERO)
	assert_eq(crowd._reaction, Crowd.Reaction.NONE)


class Taunter:
	extends WrestlerController
	func update(_w: Wrestler, _d: float) -> void:
		clear_one_shots()
		taunt = true


func test_the_button_that_skips_an_entrance_is_not_a_move_at_the_bell() -> void:
	GameState.match_entrants[0]["control"] = "human"
	Settings.entrances = true
	await _start_match()
	Settings.entrances = false
	var w := m.wrestlers[0]
	await wait_seconds(0.8)
	assert_true(m.intro)
	Input.action_press("p1_grapple")
	for i in 40:
		await wait_physics_frames(1)
		if not m.intro:
			assert_false(w.state in [Wrestler.State.GRAB_WHIFF, Wrestler.State.TIEUP, Wrestler.State.STRIKE],
				"no grab at the bell")
	assert_false(m.intro, "the entrance was skipped")
	Input.action_release("p1_grapple")


func test_first_run_after_an_unskipped_entrance_stays_held() -> void:
	GameState.match_entrants[0]["control"] = "human"
	Settings.entrances = true
	await _start_match()
	m.wrestlers[1].controller = null    # no interception as we run toward them
	for i in 3000:
		if not m.intro:
			break
		await wait_physics_frames(1)
	assert_false(m.intro)
	Input.action_press("p1_run")
	await wait_physics_frames(22)
	assert_eq(m.wrestlers[0].state, Wrestler.State.RUN)
	Input.action_release("p1_run")


func test_tag_partner_cannot_enter_while_the_other_team_is_walking_out() -> void:
	GameState.match_entrants.append({"roster": 1, "control": "cpu", "slot": 2, "difficulty": 2, "team": 0})
	GameState.match_entrants.append({"roster": 0, "control": "cpu", "slot": 3, "difficulty": 2, "team": 1})
	Settings.entrances = true
	await _start_match()
	var reserve := m.wrestlers[3]
	reserve.controller = WrestlerController.new()
	for i in 1500:
		if reserve.state == Wrestler.State.APRON:
			break
		await wait_physics_frames(1)
	assert_eq(reserve.state, Wrestler.State.APRON)
	reserve.controller.move = Vector3.BACK
	await wait_physics_frames(45)
	assert_true(m.intro)
	assert_eq(reserve.state, Wrestler.State.APRON)


func test_closing_the_pause_menu_does_not_skip_the_entrance() -> void:
	Settings.entrances = true
	await _start_match()
	Settings.entrances = false
	var ent: Entrance = m.find_children("*", "Entrance", false, false)[0]
	await wait_seconds(0.8)
	m._toggle_pause()
	await wait_process_frames(3)
	var b := InputEventJoypadButton.new()
	b.device = 0
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	Input.action_press("p1_run")       # pad B: backs out of the menu, and is a wrestling button
	m._unhandled_input(b)
	assert_false(get_tree().paused)
	await wait_process_frames(5)
	assert_false(ent._skipped, "the entrance carries on")
	assert_true(m.intro)
	Input.action_release("p1_run")
	ent._skipped = true
	await wait_seconds(0.3)


func test_nobody_fights_or_taunts_before_the_bell() -> void:
	Settings.entrances = true
	await _start_match()
	Settings.entrances = false
	for w in m.wrestlers:
		w.controller = Taunter.new()       # the CPU's occasional taunt, every chance it gets
	var taunted := false
	for i in 6000:
		if not m.intro:
			break
		for w in m.wrestlers:
			taunted = taunted or w.state == Wrestler.State.TAUNT
		await wait_physics_frames(1)
	assert_false(m.intro, "the entrances ran to the bell")
	assert_false(taunted, "nobody is in control of a wrestler during the entrances")
	for w in m.wrestlers:
		assert_eq(w.momentum, 0.0, "%s starts the match with no momentum" % w.display_name)
		assert_false(Ring.is_outside(w.global_position))


func test_each_wrestler_has_a_distinct_screen_motif() -> void:
	var used := []
	for entry in Roster.builtin() + Roster.hidden():
		assert_has(Roster.MOTIFS, entry.motif)
		assert_does_not_have(used, entry.motif, entry.name)
		used.append(entry.motif)


func test_world_champion_comes_out_last_and_the_stage_clears_on_skip() -> void:
	var belts := GameState.belts
	GameState.belts = {Roster.get_entry(2).id: 1}
	Settings.entrances = true
	await _start_match()
	GameState.belts = belts
	assert_same(m.camera._follow, m.wrestlers[0], "the other side enters before the champion")
	var start := m.camera.global_position
	await wait_seconds(0.8)
	assert_gt(m.camera.global_position.distance_to(start), 0.1, "moving shot during the pose")
	assert_true(m.hud._card.visible)
	var ent: Entrance = m.find_children("*", "Entrance", false, false)[0]
	ent._skipped = true
	await wait_process_frames(4)
	assert_false(m.intro)
	assert_false(m.hud._card.visible)
	assert_null(m.camera._follow)
	assert_eq(m.camera.fov, 42.0)
	assert_eq(m.find_children("*", "Pyro", true, false).size(), 0)


func test_tag_champions_are_introduced_together_on_screen() -> void:
	GameState.match_entrants.append({"roster": 1, "control": "cpu", "slot": 2, "difficulty": 2})
	GameState.match_entrants.append({"roster": 4, "control": "cpu", "slot": 3, "difficulty": 2})
	var belts := GameState.belts
	GameState.belts = {Roster.get_entry(2).id: 2, Roster.get_entry(4).id: 2}
	Settings.entrances = true
	await _start_match()
	assert_same(m.camera._follow, m.wrestlers[0])
	for i in 1200:
		if m.camera._follow == m.wrestlers[1]:
			break
		await wait_physics_frames(1)
	GameState.belts = belts
	var screen := m.arena.titantron
	assert_eq(screen._sub.text, "TAG TEAM CHAMPIONS")
	assert_string_contains(screen._label.text, " & ")


func test_entrance_restarts_a_shared_theme_and_times_the_reveal() -> void:
	for track in Roster.THEMES:
		assert_has(Entrance.BPM, track)
	AudioDirector.play_music("theme_bruno", 0.0)
	var previous := AudioDirector._music_on
	Settings.entrances = true
	await _start_match()
	assert_ne(AudioDirector._music_on, previous, "restart from the opening beat even on a mirror match")
	assert_null(m.hud._card)
	await wait_seconds(0.85)
	assert_true(m.hud._card.visible)
	assert_eq(m.hud._card._accent, Roster.get_entry(2).color.lerp(Color.WHITE, 0.16))
	var ent: Entrance = m.find_children("*", "Entrance", false, false)[0]
	assert_true(is_instance_valid(ent._pyro))
	assert_true(is_instance_valid(ent._light))
	ent._skipped = true
	await wait_process_frames(4)
	assert_null(ent._light)


func test_widest_created_team_fits_inside_the_plate() -> void:
	var card := EntranceCard.new()
	var root := Control.new()
	add_child_autofree(root)
	root.add_child(card)
	var name := "W".repeat(CawStore.NAME_MAX)
	var pair := name + " & " + name
	var subtitle := "W".repeat(CawStore.TAGLINE_MAX)
	card.present(pair, subtitle, Color.BLACK, false)
	assert_lte(card._measure(pair, card._title_size), EntranceCard.MAX_TEXT)
	assert_lte(card._measure(subtitle, card._sub_size), EntranceCard.MAX_TEXT)


func test_replay_skip_restores_the_exact_live_state() -> void:
	Settings.replays = true
	await _start_match()
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	for w in m.wrestlers:
		w.controller = null
	await wait_physics_frames(45)
	var here := a.global_transform
	var live_expression := a.model.acting.sample
	a.set_physics_process(false)
	var camera := get_viewport().get_camera_3d()
	var position_before := m.camera.global_transform
	var restored := []
	m.replay.done.connect(func(): restored.append(m.camera.global_transform))
	watch_signals(m.replay)
	m.replay.play(40, 40, [a, b])
	await wait_process_frames(5)
	assert_ne(get_viewport().get_camera_3d(), camera)
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	get_viewport().push_input(key)
	await wait_process_frames(4)
	assert_signal_emit_count(m.replay, "done", 1)
	assert_same(get_viewport().get_camera_3d(), camera)
	assert_false(a.is_physics_processing())
	assert_true(a.global_transform.is_equal_approx(here))
	assert_same(a.model.acting.sample, live_expression)
	assert_eq(restored, [position_before])
	assert_true(m.camera.is_processing())
	key.pressed = false
	get_viewport().push_input(key)


func test_replay_recreates_contacts_without_applying_damage() -> void:
	Settings.replays = true
	await _start_match()
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	for w in m.wrestlers:
		w.controller = null
	await wait_physics_frames(10)
	m.replay.mark("hit")
	b.struck.emit(a, b, Strikes.get_move("jab"), false)
	AudioDirector.play("jab", b.global_position)
	await wait_physics_frames(52)
	var health := b.health
	var momentum := a.momentum
	var seen := []
	m.replay.child_entered_tree.connect(func(n: Node):
		if n is HitFx or n is AudioStreamPlayer3D:
			seen.append(n.get_class()))
	await m.replay.play(m.replay.frames_since("hit") + 4, 28, [a, b])
	assert_eq(seen.count("Node3D"), 1, "one strike burst")
	assert_eq(seen.count("AudioStreamPlayer3D"), 1, "one recorded impact sound")
	assert_eq(b.health, health)
	assert_eq(a.momentum, momentum)
	assert_eq(Engine.time_scale, 1.0)


func test_ragdoll_table_replay_keeps_break_and_landing_in_sync() -> void:
	Settings.replays = true
	await _start_match()
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	a.controller = null
	b.controller = null
	b.ragdoll_falls = true
	var table := m.tables[0]
	watch_signals(table)
	var lim := float(Ring.spec()["post_half"]) - Wrestler.ROPE_MARGIN
	a.global_position = Vector3(lim - 1.2, Ring.canvas_height(), 0.0)
	b.global_position = Vector3(lim - 0.3, Ring.canvas_height(), 0.0)
	a.partner = b
	a._start_rope_toss(Vector3.RIGHT)
	var clip := b.model.anim_player.current_animation
	assert_true(clip.contains("_table_"))
	await wait_physics_frames(82)
	assert_eq(b.state, Wrestler.State.DOWN)
	var health := b.health
	var tape := m.replay
	var first := -1
	for i in tape._buf.size():
		if tape._buf[i].props.size() > 2:
			first = i
			break
	assert_gt(first, 2)
	if first < 3:
		return
	tape._stage.begin(tape)
	tape._apply(first - 2)
	assert_eq(b.model.anim_player.current_animation, clip)
	assert_true(tape._stage._copies[1].visible)
	tape._apply(first + 15)
	assert_false(tape._stage._copies[1].visible)
	for i in 6:
		assert_lt(tape._stage._copies[i + 2].global_position.y, 0.45, "slab falls clear")
	tape._stage.restore()
	assert_signal_emit_count(table, "broken", 1)
	assert_eq(b.health, health)


func test_replay_shows_intact_table_before_break_and_restores_live_ropes() -> void:
	Settings.replays = true
	await _start_match()
	for w in m.wrestlers:
		w.controller = null
	var ropes := m.ring.ropes
	ropes.set_physics_process(false)
	var still := ropes.capture_pose()
	await wait_physics_frames(12)
	var table := m.tables[0]
	table.smash()
	ropes.ropes[0].offset = Vector3.UP * 0.25
	var bent := ropes.capture_pose()
	m.ring.land(Vector3.UP * Ring.canvas_height(), 2.0)
	await wait_physics_frames(12)
	var live_mat := m.ring.canvas_pose
	assert_ne(live_mat[0], Vector4.ZERO)
	# Capture at handoff. The wait helper resumes after live physics has advanced.
	var restored := []
	m.replay.done.connect(func(): restored.append(m.ring.canvas_pose), CONNECT_ONE_SHOT)
	m.replay.play(22, 21, m.wrestlers)
	assert_eq(ropes.capture_pose(), still)
	assert_eq(m.ring.canvas_pose[0], Vector4.ZERO)
	var copies := m.replay._stage._copies
	assert_eq(copies.size(), 2 + FoldingTable.PIECES)
	for i in copies.size():
		var prop: MeshInstance3D = m.replay._stage._sources[i]
		for surface in prop.mesh.get_surface_count():
			assert_not_null(prop.get_surface_override_material(surface))
			assert_eq(copies[i].get_surface_override_material(surface), prop.get_surface_override_material(surface), "a copy looks like the prop")
	assert_true(copies[1].visible, "intact tabletop")
	assert_false(copies.back().visible, "no future fragments")
	await wait_seconds(0.47)
	assert_false(copies[1].visible)
	assert_true(copies.back().visible)
	await wait_for_signal(m.replay.done, 3.0)
	assert_false(table.intact)
	assert_false(table._intact_mesh.visible)
	assert_eq(ropes.capture_pose(), bent)
	assert_eq(restored, [live_mat])
	assert_true(m.ring.is_physics_processing())
	assert_false(ropes.is_physics_processing())


func test_replay_slow_motion_centres_on_confirmed_landing() -> void:
	Settings.replays = true
	await _start_match()
	var a := m.wrestlers[0]
	var b := m.wrestlers[1]
	a.controller = null
	b.controller = null
	a.global_position = Vector3(-0.45, Ring.canvas_height(), 0)
	b.global_position = Vector3(0.45, Ring.canvas_height(), 0)
	a.rotation.y = PI / 2
	a._start_finisher(b)
	await wait_physics_frames(5)
	assert_eq(m.replay.frames_since("finisher"), -1)
	for i in 240:
		if m.replay.frames_since("finisher") > 0:
			break
		await wait_physics_frames(1)
	var ago := m.replay.frames_since("finisher")
	assert_true(m.replay.has_runup(ago, 0.65))
	assert_eq(m._finisher_by, [a, b])
	assert_eq(m._finish_name, a.finisher_name())
	await wait_seconds(0.8)
	assert_lt(m.replay._speed(0.0, false), m.replay._speed(-0.6, false))
	assert_lt(m.replay._speed(0.0, false), m.replay._speed(0.6, false))
	var effects := []
	m.replay.child_entered_tree.connect(func(n: Node):
		if n is HitFx or n is AudioStreamPlayer:
			effects.append(n.get_class()))
	await m.replay.highlight(m.replay.frames_since("finisher"), 0.2, 0.4, [a, b], m._finish_name, false)
	assert_eq(effects.count("Node3D"), 1, "one landing")
	assert_eq(effects.count("AudioStreamPlayer"), 1, "one crowd reaction")


func test_closing_shot_reveals_the_world_title_and_returns_to_the_menu() -> void:
	await _start_match()
	var a := m.wrestlers[0]
	GameState.career_card = {"title": "world"}
	GameState.belts = {"thunder_mack": 1}
	m._finish(a, m.wrestlers[1], "COUNT-OUT")
	await wait_for_signal(m.match_ended, 2.0)
	GameState.career_card = {}
	GameState.belts = {}
	var hero := m.closing_shot.portraits[0]
	assert_eq(hero.anim_player.current_animation, "victory_thunder_mack")
	assert_eq(hero.belt_kind(), 0)
	assert_eq(AudioDirector.music_playing(), "victory_title")
	await wait_seconds(0.9)
	assert_eq(hero.belt_kind(), 1)
	assert_true(hero._world_title.is_visible_in_tree())
	assert_eq(m.hud._card._subtitle, "AND STILL WORLD CHAMPION")
	await wait_seconds(2.3)
	assert_true(m._end_menu.visible)
	assert_false(m.hud._card.visible)


func test_tag_title_portrait_includes_both_winners_in_finish_order() -> void:
	GameState.match_entrants.append({"roster": 1, "control": "cpu", "slot": 2, "difficulty": 0})
	GameState.match_entrants.append({"roster": 3, "control": "cpu", "slot": 3, "difficulty": 0})
	await _start_match()
	var winner := m.wrestlers[2]
	GameState.career_card = {"title": "tag"}
	m._finish(winner, m.wrestlers[1], "COUNT-OUT")
	await wait_for_signal(m.match_ended, 2.0)
	GameState.career_card = {}
	await wait_seconds(1.1)
	var portraits := m.closing_shot.portraits
	assert_eq(portraits.size(), 2)
	assert_same(portraits[0].look, winner.model.look)
	assert_same(portraits[1].look, winner.teammate.model.look)
	for hero in portraits:
		assert_eq(hero.belt_kind(), 2)
		assert_true(hero._tag_title.is_visible_in_tree())
	assert_eq(m.hud._card._title, m.team_name(winner))
	assert_eq(m.hud._card._subtitle, "AND NEW TAG TEAM CHAMPIONS")


func test_draw_keeps_the_live_camera_and_has_no_winner() -> void:
	await _start_match()
	m._finish(null, null, "DOUBLE COUNT-OUT")
	await wait_for_signal(m.match_ended, 2.0)
	assert_null(m.closing_shot)
	assert_same(get_viewport().get_camera_3d(), m.camera)
	assert_eq(m.hud._banner.text, "DRAW")


func test_each_arena_has_its_own_lights_screen_and_seating() -> void:
	var previous := GameState.exhibition_venue
	var counts := {}
	for id in Venues.NAMES:
		GameState.exhibition_venue = id
		var show: Match = load("res://match/match.tscn").instantiate()
		add_child(show)
		assert_eq(show.arena.venue, id)
		assert_eq(show.lighting.venue, id)
		assert_not_null(show.arena.find_child("titantron_screen", true, false))
		assert_gt(show.arena._trim.size(), 0)
		assert_eq(show.lighting._rims[0].light_color, Venues.COLORS[id][0])
		assert_eq(show.arena.crowd.venue, id)
		counts[id] = show.arena.crowd.fan_count
		show.free()
	GameState.exhibition_venue = previous
	assert_lt(counts.gym, counts.beach)
	assert_lt(counts.beach, counts.underground)
	assert_lt(counts.underground, counts.tv)
	assert_lt(counts.tv, counts.spectacular)


func test_ring_key_covers_the_canvas_and_standing_wrestlers_at_each_corner() -> void:
	var lights := ArenaLighting.new()
	add_child_autofree(lights)
	var key := lights._key
	assert_true(key.shadow_enabled)
	var forward := -key.global_basis.z
	for i in 4:
		for height in [0.0, 2.1]:
			var offset := Ring.corner(i) + Vector3.UP * float(height) - key.global_position
			assert_lt(offset.length(), key.spot_range)
			assert_lt(rad_to_deg(forward.angle_to(offset)), key.spot_angle, "corner %d at %s m" % [i, height])


func test_arena_structure_does_not_shadow_the_ring() -> void:
	for venue in Venues.NAMES:
		var arena := Arena.new(venue)
		add_child_autofree(arena)
		var meshes := arena.get_child(0).find_children("*", "MeshInstance3D", true, false)
		assert_gt(meshes.size(), 0, venue)
		for mesh: MeshInstance3D in meshes:
			assert_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s %s" % [venue, mesh.name])


## Walls that face away from the ring vanish, and their lettering reads backwards.
func test_the_house_faces_the_ring() -> void:
	for venue in Venues.NAMES:
		var scene: Node = load("res://assets/generated/arena%s.glb" % ("" if venue == "tv" else "_" + venue)).instantiate()
		for mesh: MeshInstance3D in scene.find_children("arena*", "MeshInstance3D", true, false) + scene.find_children("overhead", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				if mesh.mesh.surface_get_material(i).resource_name not in ["led_board", "wall", "seat_riser", "window", "exit_sign", "brick", "pane"]:
					continue
				var arrays := mesh.mesh.surface_get_arrays(i)
				var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var away := 0
				for k in points.size():
					if normals[k].dot(Vector3(-points[k].x, 0.0, -points[k].z)) < 0.0:
						away += 1
				assert_eq(away, 0, "%s %s" % [venue, mesh.mesh.surface_get_material(i).resource_name])
		scene.free()


func test_lamps_shine_in_every_venue_and_hold_still_without_flashes() -> void:
	for venue in Venues.NAMES:
		var arena := Arena.new(venue)
		add_child_autofree(arena)
		assert_gt(arena.lamps.flares.multimesh.instance_count, 20, venue)
		assert_gt(arena._trim.size(), 0, venue)
		var beams := arena.lamps.beams.multimesh.instance_count
		assert_true(beams == 0 if venue == "gym" else beams > 0, "%s has %d beams" % [venue, beams])
		arena._process(0.1)
		Settings.reduce_flashes = true
		arena.intensity = 1.85
		var clock := arena.lamps.clock
		var before := arena._live.keys().map(func(mat: ShaderMaterial) -> float: return mat.get_shader_parameter("clock"))
		arena._process(0.5)
		assert_eq(arena.lamps.level, 1.0)
		assert_eq(arena.lamps.clock, clock)
		var moving: Array[String] = []
		for mat: ShaderMaterial in arena._live:
			if mat.get_shader_parameter("clock") != before.pop_front():
				moving.append(mat.resource_name)
		moving.sort()
		assert_eq(moving, {"beach": ["flame", "water"], "underground": ["flame"]}.get(venue, []), "fire and water go on in %s" % venue)
		Settings.reduce_flashes = false
		arena._process(0.5)
		assert_eq(arena.lamps.level, 1.85)


func test_the_rig_clears_the_view_from_above() -> void:
	var arena := Arena.new("tv")
	add_child_autofree(arena)
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.position = Vector3(0, 4, 8)
	arena._clear_view(camera)
	assert_true(arena._overhead.visible)
	camera.position.y = 9.4
	arena._clear_view(camera)
	assert_false(arena._overhead.visible)


func test_nobody_stands_on_the_stairs() -> void:
	var a: Dictionary = Ring.spec()["arena"]
	var crowd := Crowd.new()
	add_child_autofree(crowd)
	assert_eq(Crowd.stairs(2, 8.0), [] as Array[float], "no stairs through the stage")
	for spot in crowd._seat_positions():
		var at := spot.origin
		var side := (0 if at.z > 0.0 else 2) if absf(at.z) > absf(at.x) else (1 if at.x > 0.0 else 3)
		var local := at.rotated(Vector3.UP, -side * PI / 2.0)
		var row := roundi(at.y / float(a["row_rise"])) - 1
		for x in Crowd.stairs(side, float(a["stands_inner"]) + (row + 1) * float(a["row_depth"])):
			if absf(local.x - x) < float(a["stairs_half"]):
				fail_test("a fan stands on the stairs at %s" % at)
				return
	pass_test("the stairs are clear")


func test_show_lights_follow_the_count_and_respect_reduce_flashes() -> void:
	await _start_match()
	var lights := m.lighting
	lights.direct(m.arena, 1.0, true, false, false)
	assert_lt(lights._key.light_energy, 10.0)
	lights.direct(m.arena, 1.0, false, true, false)
	assert_gt(lights._key.light_energy, 13.0)
	assert_lt(m.arena.intensity, 0.6)
	lights.near_fall()
	lights.direct(m.arena, 0.4, false, false, false)
	assert_gt(m.arena.intensity, 1.4)
	lights.direct(m.arena, 1.0, false, false, true)
	assert_gt(lights._gold, 0.95)
	Settings.reduce_flashes = true
	lights.direct(m.arena, 0.1, true, false, false)
	assert_eq(lights._key.light_energy, 14.0)
	assert_eq(m.arena.intensity, 1.0)
	assert_eq(lights._gold, 0.0)
	var angle := m.arena._t
	m.arena._process(0.5)
	assert_eq(m.arena._t, angle)
	Settings.reduce_flashes = false


func test_damage_and_fatigue_follow_health_without_moving_the_actor() -> void:
	await _start_match()
	for w in m.wrestlers:
		w.controller = null
	var a := m.wrestlers[0]
	var acting := a.model.acting
	var start := a.position
	a._damage(8.0)
	await wait_physics_frames(5)
	assert_gt(acting.sample.face.x, 0.7)
	assert_gt(acting.sample.face.y, 0.5)
	a.health = 5.0
	await wait_physics_frames(100)
	assert_gt(acting.sample.effort.z, 0.9)
	assert_gt(acting.sample.effort.y, 0.8)
	assert_gt(acting.sample.lean.length(), 0.03)
	assert_lt(a.position.distance_to(start), 0.01)
	assert_eq(a.health, 5.0)
	var wet := acting.sample.effort.y
	a.restore_health()
	await wait_physics_frames(100)
	assert_lt(acting.sample.effort.z, 0.05)
	assert_gte(acting.sample.effort.y, wet)


func test_performance_freezes_during_hitstop_and_replays_interpolate_it() -> void:
	Settings.replays = true
	await _start_match()
	var a := m.wrestlers[0]
	a.controller = null
	a.freeze(0.35)
	var still := a.model.acting.sample
	await wait_physics_frames(6)
	assert_same(a.model.acting.sample, still)
	var first := m.replay._buf.size() - 1
	var second := WrestlerActing.Sample.new()
	second.face = Vector3.ONE
	second.swing = Vector3(0.04, 0.0, 0.0)
	a.model.show_acting(second)
	await wait_physics_frames(2)
	m.replay._apply(first + 0.5)
	assert_eq(a.model.acting.sample.face, still.face.lerp(second.face, 0.5))
	assert_eq(a.model.acting.sample.swing, still.swing.lerp(second.swing, 0.5))


func test_house_lights_follow_seating_and_clear_the_stage() -> void:
	var spec: Dictionary = Ring.spec()["arena"]
	for venue in ["gym", "spectacular"]:
		var arena := Arena.new(venue)
		add_child_autofree(arena)
		var inner := float(spec["stands_inner"])
		var outer := inner + arena.crowd.rows * float(spec["row_depth"])
		for step in 16:
			arena._t = step * 1.45
			for i in arena._sweeps.size():
				var target := arena._sweep_target(i)
				var radius := maxf(absf(target.x), absf(target.z))
				assert_between(radius, inner, outer)
				if target.z < -inner:
					assert_gt(absf(target.x), float(spec["stage_half_width"]))
				var tier := (radius - inner) / float(spec["row_depth"]) + 0.5
				assert_almost_eq(target.y, tier * float(spec["row_rise"]) + 1.25, 0.001)


func test_venue_colours_change_shirts_without_moving_fans_or_signs() -> void:
	var crowd := Crowd.new()
	add_child_autofree(crowd)
	var spots := crowd._seat_positions()
	var tv := crowd._instances(spots)
	crowd.venue = "spectacular"
	var title := crowd._instances(spots)
	assert_eq(tv[1], title[1])
	var changed := 0
	for i in range(0, tv[0].size(), Crowd.INSTANCE_STRIDE):
		if tv[0][i + 12] != title[0][i + 12] or tv[0][i + 13] != title[0][i + 13]:
			changed += 1
		if tv[0].slice(i, i + 12) != title[0].slice(i, i + 12) or tv[0][i + 15] != title[0][i + 15]:
			fail_test("venue changed a seat or cheer phase")
			return
	assert_gt(float(changed), spots.size() * 0.1)
	assert_lt(float(changed), spots.size() * 0.4)


## Wherever the two are, in the ring or outside, what the house has under its roof stays out of the way.
func test_nothing_in_the_house_hides_a_wrestler_from_the_match_camera() -> void:
	var camera: BroadcastCamera = add_child_autofree(BroadcastCamera.new())
	camera.set_process(false)
	var pair: Array[Node3D] = [add_child_autofree(Node3D.new()), add_child_autofree(Node3D.new())]
	camera.targets = pair
	var places: Array[Vector3] = []
	for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for z: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			places.append(Vector3(x, 0, z) * (Ring.canvas_half() - 0.8) + Vector3.UP * Ring.canvas_height())
			if absf(x) == 1.0 or absf(z) == 1.0:
				places.append(Vector3(x, 0, z) * (Ring.canvas_half() + 1.2))
	for venue: String in Venues.NAMES:
		var arena := Arena.new(venue)
		add_child(arena)
		arena.set_process(false)
		var triangles := {}
		var faces := {}
		for part: MeshInstance3D in arena.get_child(0).find_children("*", "MeshInstance3D", true, false):
			triangles[part] = part.mesh.generate_triangle_mesh()
			faces[part] = triangles[part].get_faces()
		assert_true(triangles.has(arena._overhead) or arena._overhead == null)
		var hidden := {}
		for i in places.size():
			for j in i:
				pair[0].position = places[i]
				pair[1].position = places[j]
				camera._snap()
				arena._clear_view(camera)
				for part: MeshInstance3D in triangles:
					if not part.visible:
						continue
					for at: Vector3 in [places[i], places[j]]:
						var covered := 0
						for up: float in [0.9, 1.4, 1.75]:          # hips, chest and head
							for across: float in [-0.25, 0.0, 0.25]:
								covered += int(_blocks(triangles[part], faces[part], camera.position * part.global_transform,
										(at + Vector3(across, up, 0)) * part.global_transform))
						if covered > 2:
							hidden["%s before %s, seen from %s" % [part.name, at.snappedf(0.1), camera.position.snappedf(0.1)]] = covered
		assert_eq(hidden, {}, venue)
		arena.free()


## Whether anything is drawn between two points. Most of the house has only an inside.
func _blocks(mesh: TriangleMesh, faces: PackedVector3Array, from: Vector3, to: Vector3) -> bool:
	var way := from.direction_to(to)
	while true:
		var hit := mesh.intersect_segment(from, to)
		if hit.is_empty():
			return false
		var i: int = hit.face_index * 3
		if (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).dot(way) < 0.0:
			return true
		from = hit.position + way * 0.005
	return false
