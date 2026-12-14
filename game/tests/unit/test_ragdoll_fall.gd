extends GutTest

const S := Wrestler.State


func _sample(m: WrestlerModel, clip: String, time: float, bone: String) -> Vector3:
	m.play(clip, 0.0)
	m.anim_player.seek(time, true)
	return m.skeleton.get_bone_global_pose(m.skeleton.find_bone(bone)).origin


func test_falls_keep_endpoints_and_clear_the_mat(height = use_parameters([0.88, 1.0, 1.12])) -> void:
	var m := WrestlerModel.new()
	add_child_autofree(m)
	m.look.height = height
	m.apply_look()
	var sk := m.skeleton
	for clip in RagdollFall.CLIPS:
		var variant := m.ragdoll_clip(clip, 4.0)
		var length := m.anim_player.get_animation(clip).length
		assert_eq(m.anim_player.get_animation(variant).length, length)
		for t in [0.0, length]:
			for bone in ["head", "hand.L", "hand.R", "toe.L", "toe.R"]:
				assert_almost_eq(_sample(m, variant, t, bone), _sample(m, clip, t, bone),
					Vector3.ONE * 0.001, clip + " " + bone)
		m.play(variant, 0.0)
		var low := INF
		for frame in 49:
			m.anim_player.seek(frame / 60.0, true)
			for bone in ["hand.L", "hand.R", "foot.L", "foot.R", "toe.L", "toe.R"]:
				low = minf(low, sk.get_bone_global_pose(sk.find_bone(bone)).origin.y)
		assert_gt(low, 0.025, clip + " minimum extremity height")


func test_replay_can_seek_an_earlier_fall_after_a_different_push() -> void:
	var m := WrestlerModel.new()
	add_child_autofree(m)
	var clip := "knockdown"
	var start := _sample(m, clip, 0.4, "hand.L")
	var first := m.ragdoll_clip(clip, 4.0)
	var wrist := _sample(m, first, 0.4, "hand.L")
	assert_gt(start.distance_to(wrist), 0.05)
	var second := m.ragdoll_clip(clip, 2.0)
	assert_ne(first, second)
	assert_gt(wrist.distance_to(_sample(m, second, 0.4, "hand.L")), 0.001)
	assert_eq(_sample(m, first, 0.4, "hand.L"), wrist)
	assert_eq(_sample(m, clip, 0.4, "hand.L"), start)
	assert_eq(m.ragdoll_clip(clip, 4.0), first)


func test_rope_landings_clear_both_surfaces(height = use_parameters([0.88, 1.0, 1.12])) -> void:
	var m := WrestlerModel.new()
	add_child_autofree(m)
	m.look.height = height
	m.apply_look()
	for clip in RagdollFall.RINGSIDE:
		var info: Dictionary = WrestlerModel.manifest().animations[clip]
		var end := _sample(m, clip, info.length, "foot.L")
		for top in [0.0, FoldingTable.SIZE.y + 0.03]:
			var variant := m.ragdoll_clip(clip, 0.0, top)
			var y: float = _sample(m, variant, info.events.impact, "hips").y * height + Ring.canvas_height()
			assert_almost_eq(y, top + 0.19 * height, 0.02, clip + " hips at contact")
			var low := INF
			for f in range(30, ceili(info.length * 60.0) + 1):
				var t := f / 60.0
				m.anim_player.seek(t, true)
				for bone in ["hand.L", "hand.R", "foot.L", "foot.R", "toe.L", "toe.R", "head"]:
					var pos := m.skeleton.get_bone_global_pose(m.skeleton.find_bone(bone)).origin
					var surface: float = top if t <= info.events.impact else 0.0
					low = minf(low, pos.y * height + Ring.canvas_height() - surface)
			assert_gt(low, 0.0, clip + " clearance")
			assert_almost_eq(_sample(m, variant, info.length, "foot.L"), end, Vector3.ONE * 0.001, clip + " end pose")


func test_short_wrestler_clears_the_apron_during_the_handoff_to_down() -> void:
	var m := WrestlerModel.new()
	add_child_autofree(m)
	m.look.height = 0.88
	m.apply_look()
	m.set_apron_clearance(true)
	var clip := m.ragdoll_clip("fall_over_ropes", 0.0)
	var sk := m.skeleton
	var edge := float(Ring.spec().post_half) - Wrestler.ROPE_MARGIN
	var start := Transform3D(Basis.IDENTITY, Vector3(0, Ring.canvas_height(), -edge))
	var info: Dictionary = WrestlerModel.manifest().animations.fall_over_ropes
	for anim in [clip, "down"]:
		m.transform = start if anim == clip else start * Grapples.root_xform(info.root_end, m.look.height)
		var before := m.transform
		_sample(m, anim, info.length if anim == clip else 0.0, "head")
		m._clearance._process_modification()
		var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head")).origin
		assert_gt(-head.z, Ring.canvas_half() + 0.2)
		assert_eq(m.transform, before, "visual correction leaves the actor in place")


func test_wrestlers_keep_the_setting_they_started_with() -> void:
	var saved := Settings.ragdoll_falls
	for enabled in [false, true]:
		Settings.ragdoll_falls = enabled
		var w := Wrestler.new()
		add_child_autofree(w)
		Settings.ragdoll_falls = not enabled
		w._enter(S.KNOCKDOWN)
		assert_eq(w.model.anim_player.current_animation.begins_with("ragdoll_"), enabled)
		assert_eq(w.model._clearance != null, enabled)
	Settings.ragdoll_falls = saved
