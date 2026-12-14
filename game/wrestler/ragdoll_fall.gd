class_name RagdollFall
extends RefCounted
## Partial active ragdoll. The torso drives the fall. Each limb segment follows
## its moving parent with a damped spring, limited swing and a contact plane.
## Solve once in model space so replay can seek either way without re-simulating.

const COLLAPSE_TIME := 0.16
const HZ := 60.0
const DT := 1.0 / HZ
const RINGSIDE := ["fall_over_ropes", "rope_toss_d", "apron_fall", "apron_pull_d"]
const CLIPS := ["knockdown", "fall_dropkick", "fall_tackle"]


## A short wrestler can land with their head inside the apron. Correct the
## drawn pose after blending, including replay seeks and the handoff to DOWN.
class ApronClearance:
	extends SkeletonModifier3D

	var player: AnimationPlayer

	func _process_modification() -> void:
		var clip := player.assigned_animation
		if not (clip.begins_with("ragdoll_fall_over_ropes") or clip.begins_with("ragdoll_rope_toss_d")
				or clip.begins_with("ragdoll_apron_")
				or clip in ["down", "down_hit", "getup", "getup_tired"]):
			return
		var sk := get_skeleton()
		var hips := sk.find_bone("hips")
		var pelvis := sk.get_bone_global_pose(hips)
		var center := sk.global_transform * pelvis.origin
		if not Ring.is_outside(center):
			return
		var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head")).origin
		var axis := 0 if absf(center.x) > absf(center.z) else 2
		var side := signf(center[axis])
		var gap := Ring.canvas_half() + 0.22 - side * head[axis]
		if gap <= 0.0:
			return
		var shift := Vector3.ZERO
		shift[axis] = side * gap * (1.0 - smoothstep(1.1, 1.65, head.y))
		pelvis.origin += sk.global_basis.inverse() * shift
		sk.set_bone_global_pose(hips, pelvis)


class Segment:
	var tip := Vector3.ZERO
	var velocity := Vector3.ZERO
	var length: float
	var radius: float
	var swing: float
	var stiffness: float

	func _init(size: float, clearance: float, degrees: float, spring: float) -> void:
		length = size
		radius = clearance
		swing = deg_to_rad(degrees)
		stiffness = spring

	func step(pose: Transform3D, gravity: float, weight: float, floor_height: float) -> Quaternion:
		var anchor := pose.origin
		var axis := pose.basis.y
		var target := anchor + axis * length
		if weight <= 0.0:
			tip = target
			return Quaternion.IDENTITY

		# Inertia carries the extremity past its target when the torso stops.
		velocity += ((target - tip) * stiffness + Vector3.DOWN * gravity) * DT
		velocity *= exp(-11.0 * DT)
		var next := tip + velocity * DT
		var delta := Quaternion(axis, (next - anchor).normalized())
		var turn := Quaternion.IDENTITY.slerp(delta, minf(1.0, swing / maxf(delta.get_angle(), 0.001)))
		var direction := turn * axis
		# Project onto the circle where the fixed-length link meets the canvas.
		var floor_y := clampf((floor_height + radius - anchor.y) / length, -1.0, 1.0)
		var contact := direction.y < floor_y
		if contact:
			direction.y = 0.0
			direction = direction.normalized() * sqrt(1.0 - floor_y * floor_y)
			direction.y = floor_y
			turn = Quaternion(axis, direction)
		var bounce := maxf(-velocity.y * 0.32, 0.0)
		next = anchor + direction * length
		velocity = (next - tip) / DT
		if contact:
			velocity *= 0.72
			velocity.y = bounce
		tip = next
		return Quaternion.IDENTITY.slerp(turn, weight)


## The rig's local +Y points to the next joint. Only rewrite rotations, keeping
## bone lengths, the root track and the final transition to DOWN intact.
static func bake(sk: Skeleton3D, source: Animation, speed: float, height: float,
		drop := 0.0, impact := 0.0, tabletop := 0.0) -> Animation:
	if drop > 0.0:
		source = _ringside_pose(source, impact, tabletop / height)
	var result := source.duplicate() as Animation
	var links: Dictionary[int, Segment] = {}
	var toes: Dictionary[int, Vector3] = {}
	var poses: Array[Transform3D] = []
	var rotations := PackedInt32Array()
	var positions := PackedInt32Array()
	var path := String(source.track_get_path(0)).get_slice(":", 0)
	for i in sk.get_bone_count():
		var bone := String(sk.get_bone_name(i))
		var node := NodePath(path + ":" + bone)
		poses.append(sk.get_bone_rest(i))
		positions.append(source.find_track(node, Animation.TYPE_POSITION_3D))
		var track := source.find_track(node, Animation.TYPE_ROTATION_3D)
		rotations.append(track)
		var part := bone.get_slice(".", 0)
		if part not in ["upper_arm", "forearm", "thigh", "shin", "foot"]:
			continue
		var child := sk.get_bone_children(i)[0]
		if part == "foot":
			toes[i] = sk.get_bone_rest(child).origin
		else:
			var size := sk.get_bone_rest(child).origin.length()
			var arm := part in ["upper_arm", "forearm"]
			var hinge := part in ["forearm", "shin"]
			# A braced arm and opposite leg resist more than the loose side.
			var spring := 470.0 if bone.ends_with(".L") == arm else 305.0
			links[i] = Segment.new(size, 0.09 if arm else 0.11, 11.0 if hinge else 24.0, spring)
		for k in range(result.track_get_key_count(track) - 1, -1, -1):
			result.track_remove_key(track, k)

	# A ringside slam keeps its paired grip until the table actually breaks.
	var recoil := impact > 0.0 and drop == 0.0
	var start := impact if recoil else (0.30 if drop > 0.0 else 0.0)
	var frames := roundi(source.length * HZ)
	for frame in frames + 1:
		var t := source.length * frame / frames
		var weight := smoothstep(start, start + (0.06 if recoil else 0.13), t) * smoothstep(0.0, 0.16, source.length - t)
		if recoil and t > impact and t - DT <= impact:
			for limb in links.values():
				limb.velocity = Vector3.UP * 3.5
		# Integrate the same decelerating push as the wrestler, measured in rig units.
		var travel := minf(t, speed / 9.0)
		var offset := Vector3.FORWARD * (speed - 4.5 * travel) * travel / height
		offset.y = drop / height
		var plane := tabletop / height * (1.0 - smoothstep(impact, impact + COLLAPSE_TIME, t))
		for i in sk.get_bone_count():
			var parent := sk.get_bone_parent(i)
			var base := poses[parent] if parent >= 0 else Transform3D(Basis.IDENTITY, offset)
			var local := sk.get_bone_rest(i)
			if positions[i] >= 0:
				local.origin = source.position_track_interpolate(positions[i], t)
			if rotations[i] >= 0:
				local.basis = Basis(source.rotation_track_interpolate(rotations[i], t))
			var pose := base * local
			if toes.has(i):
				# Flex the ankle on contact, before a pointed boot can pierce the mat.
				var toe := pose.basis * toes[i]
				var lift := plane + 0.035 - pose.origin.y - toe.y
				if lift > 0.0:
					var up := toe.normalized()
					var angle := asin(clampf((plane + 0.035 - pose.origin.y) / toe.length(), -1.0, 1.0))
					up = up.rotated(up.cross(Vector3.UP).normalized(), angle - asin(up.y))
					pose.basis = Basis(Quaternion(toe.normalized(), up)) * pose.basis
			elif links.has(i):
				var link := links[i]
				var correction := link.step(pose, 9.8 / height, weight, plane)
				pose.basis = Basis(correction) * pose.basis
			if toes.has(i) or links.has(i):
				var rotation := (base.basis.inverse() * pose.basis).get_rotation_quaternion()
				result.rotation_track_insert_key(rotations[i], t, rotation)
			poses[i] = pose
	return result


## Both rope clips turn the root and hips by half a turn *after* landing.
## Interpolating those independently swings the legs under the floor. Roll
## about the body's long axis in flight, then cancel the remaining root yaw.
static func _ringside_pose(source: Animation, impact: float, top: float) -> Animation:
	var clip := source.duplicate() as Animation
	var path := String(source.track_get_path(0)).get_slice(":", 0)
	var root := source.find_track(NodePath(path + ":root"), Animation.TYPE_ROTATION_3D)
	var hips := source.find_track(NodePath(path + ":hips"), Animation.TYPE_ROTATION_3D)
	var pelvis := source.find_track(NodePath(path + ":hips"), Animation.TYPE_POSITION_3D)
	var final := source.rotation_track_interpolate(root, source.length) * source.rotation_track_interpolate(hips, source.length)
	var face_down := source.rotation_track_interpolate(root, impact) * source.rotation_track_interpolate(hips, impact)
	var roll := face_down.inverse() * final
	for track in [hips, pelvis]:
		for k in range(clip.track_get_key_count(track) - 1, -1, -1):
			clip.track_remove_key(track, k)
	var frames := roundi(source.length * HZ)
	for frame in frames + 1:
		var t := source.length * frame / frames
		var yaw := source.rotation_track_interpolate(root, t)
		var facing := yaw * source.rotation_track_interpolate(hips, t)
		var amount := smoothstep(impact - 0.33, impact - 0.03, t)
		facing = facing * Quaternion.IDENTITY.slerp(roll, amount) if t < impact else final
		clip.rotation_track_insert_key(hips, t, yaw.inverse() * facing)
		var p := source.position_track_interpolate(pelvis, t)
		if top > 0.0:
			# Meet the top at the existing smash event. Follow the collapsing
			# surface down to the floor before recovery.
			var rise := smoothstep(impact - 0.26, impact - 0.06, t)
			var collapse := smoothstep(impact, impact + COLLAPSE_TIME, t)
			p += (yaw.inverse() * Vector3.UP) * top * rise * (1.0 - collapse)
		clip.position_track_insert_key(pelvis, t, p)
	return clip
