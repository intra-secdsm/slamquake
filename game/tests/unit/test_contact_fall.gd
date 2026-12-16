extends GutTest

var m: Match
var w: Wrestler
var fall: ContactFall
var sk: Skeleton3D
var ap: AnimationPlayer
const DT := 1.0 / 60.0


func before_each() -> void:
	GameState.match_entrants = [
		{"roster": 0, "control": "cpu", "slot": 0, "difficulty": 2},
		{"roster": 2, "control": "cpu", "slot": 1, "difficulty": 2},
	]
	DevTools._args["contact-falls"] = ""
	m = load("res://match/match.tscn").instantiate()
	add_child_autofree(m)
	DevTools._args.erase("contact-falls")
	w = m.wrestlers[0]
	w.ragdoll_falls = true
	w.state = Wrestler.State.KNOCKDOWN
	w.global_transform = Transform3D(Basis.IDENTITY, Vector3.UP * Ring.canvas_height())
	m.wrestlers[1].position.x = 5.0
	w._play("knockdown", 0.0)
	sk = w.model.skeleton
	ap = w.model.anim_player
	fall = w.model.contact_fall


func _step(t: float) -> void:
	ap.seek(t, true)
	fall.advance(w, m, DT)


func _point(bone: String, distance := 0.0) -> Vector3:
	return sk.global_transform * (sk.get_bone_global_pose(sk.find_bone(bone)) * (Vector3.UP * distance))


func test_active_chain_keeps_the_root_and_releases_into_down(params = use_parameters([
		["knockdown", 1.0], ["fall_tackle", 0.88], ["fall_dropkick", 1.12]])) -> void:
	w.model.look.height = params[1]
	w.model.apply_look()
	w._play(params[0], 0.0, true)
	var actor := w.transform
	var low := INF
	var angles := {}
	for frame in ceili(ap.current_animation_length / DT):
		_step(frame * DT)
		if not fall.sample:
			continue
		for i in fall.sample.turns:
			angles[i] = maxf(angles.get(i, 0.0), fall.sample.turns[i].get_angle())
		fall._process_modification()
		for bone in ["head", "hand.L", "hand.R", "toe.L", "toe.R", "foot.L", "foot.R"]:
			low = minf(low, _point(bone).y - Ring.canvas_height())
	for bone in ["hips", "spine", "chest", "neck", "head", "forearm.L", "thigh.R"]:
		assert_gt(angles.get(sk.find_bone(bone), 0.0), 0.005, bone)
	assert_gt(low, 0.0)
	assert_eq(w.transform, actor)
	_step(ap.current_animation_length)
	assert_null(fall.sample)


func test_body_contact_moves_the_fall_without_damage_or_root_motion() -> void:
	_step(0.24)
	var clear := fall.sample.shift
	var other := m.wrestlers[1]
	other.position += _point("hips", 0.12) + Vector3.RIGHT * 0.14 - other.model.skeleton.to_global(
		other.model.skeleton.get_bone_global_pose(other.model.skeleton.find_bone("hips")).origin)
	var before := other.transform
	_step(0.0)
	_step(0.24)
	assert_gt(fall.sample.shift.distance_to(clear), 0.03)
	assert_eq(other.transform, before)
	assert_eq(other.health, Wrestler.MAX_HEALTH)


func test_cable_reacts_and_replay_seeks_without_another_impulse() -> void:
	_step(0.0)
	ap.seek(0.22, true)
	var cable := m.ring.ropes.ropes[6]
	cable.offset = Vector3.BACK * 0.21
	w.position.z += cable.point(0.5).z - _point("hips", 0.12).z - 0.04
	fall.advance(w, m, DT)
	var speed := cable.velocity
	assert_gt(speed.length(), 0.01)
	var first := fall.sample
	Settings.replays = true
	m.replay._physics_process(DT)
	_step(0.0)
	m.replay._physics_process(DT)
	m.replay._apply(0.0)
	assert_same(fall.sample, first)
	assert_eq(cable.velocity, speed)
	m.replay._apply(1.0)
	assert_null(fall.sample)
	Settings.replays = false


func test_table_fragment_gets_an_impulse_and_off_disables_the_solver() -> void:
	m.tables[0].smash(Vector3.UP, true)
	var fragment := m.get_child(-1) as RigidBody3D
	var box := fragment.get_child(1) as CollisionShape3D
	ap.seek(0.24, true)
	fragment.rotation.z = 0.5
	fragment.position += _point("hips", 0.12) - box.global_position
	fragment.gravity_scale = 0.0
	fragment.angular_velocity = Vector3.ZERO
	fragment.linear_velocity = Vector3.ZERO
	w.ragdoll_falls = false
	fall.advance(w, m, DT)
	assert_null(fall.sample)
	assert_eq(fragment.linear_velocity, Vector3.ZERO)
	w.ragdoll_falls = true
	fall.advance(w, m, DT)
	fall.set_physics_process(false)
	await wait_physics_frames(2)
	assert_gt(fragment.linear_velocity.length(), 0.01)


func test_live_solver_pauses_in_hitstop_and_clears_on_recovery() -> void:
	await wait_physics_frames(12)
	var pose := fall.sample
	assert_not_null(pose)
	w._freeze = 0.1
	ap.speed_scale = 0.0
	await wait_physics_frames(2)
	assert_same(fall.sample, pose)
	await wait_physics_frames(75)
	assert_null(fall.sample)


func test_ringside_tracks_the_drop_to_the_floor() -> void:
	for clip in RagdollFall.RINGSIDE:
		w._play(clip, 0.0, true)
		w.position.z = -Ring.canvas_half()
		var low := INF
		for frame in range(20, ceili(ap.current_animation_length / DT)):
			_step(frame * DT)
			fall._process_modification()
			for bone in ["head", "hand.L", "hand.R", "toe.L", "toe.R"]:
				low = minf(low, _point(bone).y)
		assert_gt(low, 0.0, clip)
		_step(ap.current_animation_length)
		assert_null(fall.sample)


func test_prone_body_supports_the_back_during_landing() -> void:
	var other := m.wrestlers[1]
	other._go_down(10.0, 0.0)
	other.model.anim_player.seek(0.0, true)
	other.position = w.position + Vector3.FORWARD * 0.38
	other.rotation.y = PI / 2
	for frame in 32:
		_step(frame * DT)
	var before := _point("chest").y
	fall._process_modification()
	assert_gt(_point("chest").y, before + 0.10)
