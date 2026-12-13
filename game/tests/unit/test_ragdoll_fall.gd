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
