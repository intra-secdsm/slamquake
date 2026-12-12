extends GutTest
## In-place strides should cancel the character's travel during the planted part
## of the step, including at non-default heights. Sample the imported bones.

func test_roster_has_looping_stances_and_steps() -> void:
	var model := WrestlerModel.new()
	add_child_autofree(model)
	for entry in Roster.builtin() + Roster.hidden():
		for motion in ["idle", "walk", "run", "entrance"]:
			var clip := "%s_%s" % [motion, entry.id]
			var anim := model.anim_player.get_animation(clip) if model.has_animation(clip) else null
			assert_not_null(anim, clip)
			if anim:
				assert_eq(anim.loop_mode, Animation.LOOP_LINEAR, clip)


func test_boot_stays_under_the_weight_on_straight_steps() -> void:
	var model := WrestlerModel.new()
	add_child_autofree(model)
	var sk := model.skeleton
	for entry in Roster.builtin() + Roster.hidden():
		model.look = entry.look
		for motion in ["walk", "run", "entrance"]:
			var clip := "%s_%s" % [motion, entry.id]
			if not model.has_animation(clip):
				fail_test("missing " + clip)
				return
			var info: Dictionary = WrestlerModel.manifest().animations[clip]
			var ap := model.anim_player
			ap.play(clip, 0.0)
			# Contact starts half a cycle later on the right. Include half frames
			# to catch interpolation errors between the 30 Hz baked keys.
			for side in ["L", "R"]:
				var foot := sk.find_bone("foot." + side)
				var contact := 0.0 if side == "L" else float(info.length) * 0.5
				var start := Vector3.ZERO
				var drift := 0.0
				for frame in range(9 if motion == "run" else 21):
					var t := frame / 60.0
					ap.seek(contact + t, true)
					var world := sk.to_global(sk.get_bone_global_pose(foot).origin)
					world.z += t * info.stride / info.length * model.look.height
					if frame == 0:
						start = world
					drift = maxf(drift, start.distance_to(world))
				assert_lt(drift, 0.025, clip + " " + side)


func test_created_wrestlers_borrow_a_suitable_style() -> void:
	# A saved ID can coincide with a shared animation suffix.
	assert_eq(Wrestler.motion_for({"id": "tired", "style": "technician"}), "silas_wren")
	assert_eq(Wrestler.motion_for({"id": "custom_a", "stats": {"speed": 5}}), "zip_volta")
	assert_eq(Wrestler.motion_for({"id": "custom_b", "style": "powerhouse"}), "bruno_kessler")
	for style in CpuController.STYLES:
		var profile := Wrestler.motion_for({"style": style})
		assert_true(WrestlerModel.manifest().animations.has("run_" + profile), style)
