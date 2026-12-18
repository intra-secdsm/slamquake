class_name PairPose
extends SkeletonModifier3D
## Fit the animated bodies in rig space only. The modifier runs after blending
## and seeking, and Godot restores the authored pose after skinning.

# Keep a new record per move so replay frames never depend on live partners.
class Contact:
	var ratio: float
	var entry: Transform3D
	var move: String
	var role: String


var contact: Contact
var player: AnimationPlayer


func begin(id: String, role: String, height: float, other_height: float, entry: Transform3D) -> void:
	contact = Contact.new()
	contact.move = id
	contact.role = role
	contact.ratio = other_height / height
	contact.entry = entry
	contact.entry.origin /= height


func _process_modification() -> void:
	if player.current_animation in ["getup", "getup_tired"]:
		_plant(get_skeleton(), player.current_animation_position, 0.35, 0.64)
	elif contact and player.current_animation != "":
		_fit(get_skeleton(), player.current_animation, player.current_animation_position)


## Fade only during the load and release. Planted wrestlers keep their own
## scale, and the airborne partner follows the support point at that scale.
static func _hold(t: float, start: float, up: float, release: float, end: float) -> float:
	return smoothstep(start, up, t) * (1.0 - smoothstep(release, end, t))


func _fit(sk: Skeleton3D, clip: String, t: float) -> void:
	var delta := contact.ratio - 1.0
	var offset := Vector3.ZERO
	match clip:
		"jab":
			if contact.move == "apron_jab":
				var weight := _hold(t, 0.0, 0.09, 0.15, 0.32)
				_turn(sk, "spine", Vector3.RIGHT, clampf(0.27 + delta * 0.8, 0.12, 0.5) * weight)
				_reach(sk, "L", contact.entry.origin, weight)
		"apron_suplex_d":
			# Stack the hips above the lifter's hands, then release into the fall.
			var lift := _hold(t, 0.32, 0.7, 1.0, 1.32)
			offset = Vector3(0, 1.93 * delta, 0.25 * contact.ratio - 0.42) * lift
		"apron_suplex_a":
			var lift := _hold(t, 0.48, 0.7, 1.0, 1.18)
			_turn(sk, "spine", Vector3.RIGHT, 0.22 * lift)
			for side in ["L", "R"]:
				var grip := Vector3(0.12 if side == "L" else -0.12, 1.86, 0.25)
				_reach(sk, side, grip, lift)
		"apron_pull_a":
			# Follow the waist over the rope, then let the roll carry it away.
			var lift := smoothstep(0.22, 0.41, t)
			var waist := Vector3(0, 1.18 + lift * 1.1, 0.05 + smoothstep(0.2, 0.58, t)) * contact.ratio
			for side in ["L", "R"]:
				_reach(sk, side, waist, _hold(t, 0.09, 0.24, 0.43, 0.61))
		"riot_spiral_a":
			# Sweep across the opponent's upper chest at their own height.
			var target := Vector3(0.1, 1.43, 1.04) * contact.ratio
			_reach(sk, "R", target, _hold(t, 0.66, 0.79, 0.82, 0.96))
		"death_knell_d":
			offset = Vector3(0, 1.45, 0.30) * delta * _hold(t, 0.46, 0.80, 1.68, 1.83)
		"full_bloom_d":
			# Let the neck follow the jumping shoulder without pushing a taller
			# partner's feet through the canvas.
			var hook := _hold(t, 0.22, 0.40, 0.78, 1.06)
			_turn(sk, "spine", Vector3.RIGHT, minf(delta, 0.0) * 1.8 * hook)
			var head := _point(sk, "head")
			offset = (Vector3(0.02, 1.41, 0.24) * contact.ratio - head) * hook
			offset.y = maxf(offset.y, 0.03 - minf(_point(sk, "toe.L").y, _point(sk, "toe.R").y))
		"overdrive_d":
			offset = Vector3(0.24, 1.30, 0.06) * delta * _hold(t, 0.60, 0.78, 0.80, 0.98)
		"hammer_fall_a":
			_reach(sk, "R", Vector3(0.22, 1.16, 0.47), _hold(t, 0.58, 0.90, 0.98, 1.21))
		"hammer_fall_d":
			offset = _point(sk, "hips") * delta * _hold(t, 0.33, 0.58, 1.36, 1.56)
		"cold_front_a":
			_reach(sk, "R", Vector3(-0.08, 1.70, 0.34), _hold(t, 0.54, 0.85, 1.03, 1.29))
		"cold_front_d":
			# Carry the opponent across the chest, away from the attacker's face.
			var carry := _hold(t, 0.50, 0.75, 1.03, 1.37)
			offset = (_point(sk, "chest") * delta + Vector3(0, 0.11, 0.20) * contact.ratio) * carry
		"clock_out_a":
			_reach(sk, "L", Vector3(0.36, 0.19, -0.20), _hold(t, 1.05, 1.17, 1.27, 1.52))
		"clock_out_d":
			# Fold at the waist under the left arm. Adjust the bend for the
			# attacker's height while the boots stay on the mat until takeoff.
			var hold := _hold(t, 0.04, 0.36, 0.79, 1.13)
			_turn(sk, "hips", Vector3.RIGHT, 0.88 * hold)
			_turn(sk, "spine", Vector3.RIGHT, 2.1 * delta * hold)
			var grip := Vector3(0.23, 0.0, 0.32) * contact.ratio
			offset = (grip - _point(sk, "head")) * hold
			offset.y = (0.03 - minf(_point(sk, "toe.L").y, _point(sk, "toe.R").y)) * hold
			# Follow the falling shoulder until impact, then roll clear.
			var flight := _hold(t, 0.79, 0.96, 1.27, 1.55)
			var fall := smoothstep(0.98, 1.27, t)
			var anchor := Vector3(0.30, lerpf(1.53, 0.16, fall), lerpf(0.04, -0.39, smoothstep(0.91, 1.20, t)))
			var head := _point(sk, "head")
			offset = offset.lerp(anchor * contact.ratio - head, flight)
			offset.y = maxf(offset.y, 0.12 - head.y)
		"last_chime_d":
			# Keep the inverted head beside the supporting shoulder during the hold.
			var grip := Vector3(0.29, 1.38, 0.19) * contact.ratio
			offset = (grip - _point(sk, "head")) * _hold(t, 0.54, 0.79, 1.31, 1.52)
		"thunder_bomb_d":
			offset = Vector3(0, 1.49, 0.06) * delta * _hold(t, 0.3, 0.82, 1.15, 1.5)
		"quetzal_rana_a":
			offset = Vector3(0, 1.42, 0.81) * delta * _hold(t, 0.2, 0.43, 0.83, 1.07)
		"supernova_d":
			offset = Vector3(0, 1.46, 0.13) * delta * _hold(t, 0.24, 0.55, 1.4, 1.58)
		"system_crash_d":
			# Pivot round the supporting shoulder as the carrier turns.
			var chest := _point(sk, "chest")
			offset = Vector3(chest.x, 1.47, chest.z) * delta * _hold(t, 0.2, 0.52, 0.97, 1.27)
		"checkmate_a":
			# Follow the near hip until the bridge releases the opponent.
			var hip := Vector3(-0.08, 1.2, 0.44).lerp(Vector3(-0.34, 1.88, -0.15), smoothstep(0.7, 0.88, t))
			_reach(sk, "L", hip, _hold(t, 0.62, 0.73, 0.84, 0.99))
		"checkmate_d":
			offset = Vector3(-0.1, 1.43, 0.05) * delta * _hold(t, 0.62, 0.78, 0.84, 1.16)
		"wipeout_d":
			# Adjust the stagger distance before the spear, while the target is stepping.
			offset.z = 1.48 * delta * _hold(t, 0.14, 0.62, 0.98, 1.32)
		"iron_drop_d":
			var lift := _hold(t, 0.3, 0.84, 1.15, 1.4)
			var neck := _point(sk, "neck")
			# Rise directly from the standing grip. Blending two independent
			# lifts would make a tall opponent bob back down before release.
			var high := Vector3(-0.16, 1.97, 0.33) * contact.ratio
			if t <= 1.15:
				var grip := Vector3(0, 1.56, 0.71).lerp(high, lift)
				offset = (grip - neck) * smoothstep(0.28, 0.36, t)
			else:
				offset = (high - Vector3(0, 2.38, 0.69)) * lift
			# Draw the knees up so a tall opponent clears a short carrier's boots.
			for side in ["L", "R"]:
				_turn(sk, "thigh." + side, Vector3.RIGHT, 0.24 * lift)
				_turn(sk, "shin." + side, Vector3.RIGHT, -1.28 * lift)
		"iron_drop_a":
			var grip := Vector3(0, 1.56, 0.61) * contact.ratio
			grip = grip.lerp(Vector3(-0.16, 1.94, 0.26), smoothstep(0.3, 0.84, t))
			_reach(sk, "R", grip, _hold(t, 0.08, 0.3, 1.15, 1.32))
		"volt_shock_a":
			# Sit back under the hooked jaw during the turn.
			offset.z = -0.21 * _hold(t, 0.08, 0.39, 0.42, 0.85)
		"volt_shock_d":
			# Fold over the shoulder without moving either planted boot.
			var bend := clampf(1.15 - contact.ratio * 0.91, 0.0, 0.5)
			var hook := _hold(t, 0.2, 0.4, 0.41, 0.6)
			_turn(sk, "spine", Vector3.RIGHT, -(0.73 + bend * 1.65) * hook)
			_turn(sk, "spine", Vector3.UP, -0.56 * hook)
		"suplex_d":
			if contact.move == "double_suplex":
				offset = Vector3(0, 1.55 * delta, -0.15) * _hold(t, 0.3, 0.7, 1.0, 1.35)
		"suplex_a":
			if contact.move == "double_suplex":
				var lead := contact.role == "a"
				_reach(sk, "R" if lead else "L", Vector3(-0.31 if lead else 0.31, 1.83, 0.18),
					_hold(t, 0.3, 0.7, 1.0, 1.23))
		"cover_a", "cover_hold", "cover_release":
			_cover(sk, clip, t, delta)
			if clip == "cover_release":
				_plant(sk, t, 0.16, 0.29)
		_:
			return
	if offset != Vector3.ZERO:
		var root := sk.find_bone("root")
		sk.set_bone_pose_position(root, sk.get_bone_pose_position(root) + offset)


func _cover(sk: Skeleton3D, clip: String, t: float, delta: float) -> void:
	var root := sk.find_bone("root")
	var pose := sk.get_bone_global_pose(root)
	var weight := 1.0
	if clip == "cover_a":
		# The gameplay anchor changes immediately. Carry the old stance into the dive.
		pose = contact.entry.interpolate_with(pose, smoothstep(0.0, 0.36, t))
		weight = smoothstep(0.12, 0.45, t)
	elif clip == "cover_release":
		weight = 1.0 - smoothstep(0.0, 0.28, t)

	pose.origin.z += 0.5 * delta * weight
	sk.set_bone_global_pose(root, pose)
	var lean := (0.36 - delta * 0.64) * weight
	_turn(sk, "spine", Vector3.RIGHT, lean)
	for side in ["L", "R"]:
		_turn(sk, "upper_arm." + side, Vector3.RIGHT, -lean)


# Take up the fore-aft travel of the boots with the hips as the legs extend.
# The tired get-up finishes staggered, so follow the midpoint of the pair.
static func _plant(sk: Skeleton3D, t: float, start: float, planted: float) -> void:
	if t < start - 0.05:
		return
	var left := _point(sk, "toe.L")
	var right := _point(sk, "toe.R")
	var center := (left.z + right.z) * 0.5
	var stance := lerpf(0.17, 0.13, smoothstep(0.04, 0.22, absf(left.z - right.z)))
	var root := sk.find_bone("root")
	var pos := sk.get_bone_pose_position(root)
	pos.z += (stance - center) * smoothstep(start, planted, t)
	pos.y += maxf(0.0, 0.025 - minf(left.y, right.y)) * smoothstep(start - 0.05, start, t)
	sk.set_bone_pose_position(root, pos)


static func _point(sk: Skeleton3D, bone: String) -> Vector3:
	return sk.get_bone_global_pose(sk.find_bone(bone)).origin


static func _turn(sk: Skeleton3D, bone: String, axis: Vector3, angle: float) -> void:
	var index := sk.find_bone(bone)
	var pose := sk.get_bone_global_pose(index)
	pose.basis = Basis(axis, angle) * pose.basis
	sk.set_bone_global_pose(index, pose)


static func _reach(sk: Skeleton3D, side: String, target: Vector3, weight: float) -> void:
	var arm := "upper_arm." + side
	var pivot := _point(sk, arm)
	var hand := _point(sk, "hand." + side)
	var rotation := Quaternion((hand - pivot).normalized(), (target - pivot).normalized())
	var index := sk.find_bone(arm)
	var pose := sk.get_bone_global_pose(index)
	pose.basis = Basis(Quaternion.IDENTITY.slerp(rotation, weight)) * pose.basis
	sk.set_bone_global_pose(index, pose)
