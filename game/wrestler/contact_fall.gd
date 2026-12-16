class_name ContactFall
extends SkeletonModifier3D
## Experimental active ragdoll. Integrate world-space joint targets once per
## physics tick. Rendering and replay only apply the resulting local rotations.

# Tip distance, contact radius and maximum extra swing in degrees.
const LINKS := {
	"hips": Vector3(0.12, 0.16, 8), "spine": Vector3(0.18, 0.17, 7),
	"chest": Vector3(0.22, 0.16, 8), "neck": Vector3(0.11, 0.08, 6),
	"head": Vector3(0.13, 0.12, 12), "upper_arm": Vector3(0.31, 0.085, 21),
	"forearm": Vector3(0.28, 0.07, 15), "hand": Vector3(0.10, 0.055, 12),
	"thigh": Vector3(0.44, 0.115, 16), "shin": Vector3(0.44, 0.09, 12),
	"foot": Vector3(0.15, 0.045, 12)
}

class Sample:
	var shift := Vector3.ZERO
	var turns: Dictionary[int, Quaternion] = {}

	func blend(other: Sample, weight: float) -> Sample:
		if not other or weight <= 0.0:
			return self
		var pose := Sample.new()
		pose.shift = shift.lerp(other.shift, weight)
		for i in turns:
			pose.turns[i] = turns[i].slerp(other.turns[i], weight)
		return pose

var wrestler: Wrestler
var sample: Sample
var _tips: Dictionary[int, Vector3] = {}
var _velocities: Dictionary[int, Vector3] = {}
var _clip := ""
var _time := 0.0


func _physics_process(delta: float) -> void:
	if wrestler.is_physics_processing():
		advance(wrestler, wrestler.get_parent() as Match, delta)


func _process_modification() -> void:
	if not sample:
		return
	var sk := get_skeleton()
	var hips := sk.find_bone("hips")
	sk.set_bone_pose_position(hips, sk.get_bone_pose_position(hips) + sample.shift)
	for i in sample.turns:
		sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * sample.turns[i])


func advance(w: Wrestler, arena: Match, dt: float) -> void:
	var ap := w.model.anim_player
	var clip := ap.current_animation
	if not w.ragdoll_falls or not clip.begins_with("ragdoll_"):
		sample = null
		_clip = ""
		return
	if ap.speed_scale == 0.0:
		if clip != _clip:
			sample = null
		return
	var t := ap.current_animation_position
	if clip != _clip or t < _time:
		_tips.clear()
		_velocities.clear()
	_clip = clip
	_time = t
	var start := 0.08 if w._anim == "fall_over_ropes" else 0.0
	if w._anim in ["apron_pull_d", "rope_toss_d"]:
		start = 0.30
	if w._anim not in RagdollFall.CLIPS and w._anim not in RagdollFall.RINGSIDE:
		start = w._event(w._anim, "impact", 0.0)
	var weight := smoothstep(start, start + 0.09, t) * smoothstep(0.0, 0.16, ap.current_animation_length - t)
	sample = null
	if weight <= 0.0:
		return
	sample = Sample.new()
	var sk := get_skeleton()
	var scale_factor := sk.global_basis.y.length()
	var obstacles := _body_points(w, arena)
	var boxes: Array[CollisionShape3D] = []
	for child in arena.get_children():
		if child is RigidBody3D and not child.freeze and child.collision_layer & 4:
			for shape in child.get_children():
				if shape is CollisionShape3D and shape.shape is BoxShape3D and not shape.disabled:
					boxes.append(shape)
	var reactions := {}
	var poses: Array[Transform3D] = []
	var lift := 0.0
	var hips := sk.find_bone("hips")
	var root := sk.get_bone_parent(hips)
	var floor_y := 0.0 if w._anim in RagdollFall.RINGSIDE else w.global_position.y
	for i in sk.get_bone_count():
		var parent := sk.get_bone_parent(i)
		var base := poses[parent] if parent >= 0 else sk.global_transform
		var pose := base * sk.get_bone_pose(i)
		poses.append(pose)
		var name_part := String(sk.get_bone_name(i)).get_slice(".", 0)
		if not LINKS.has(name_part):
			continue
		var link: Vector3 = LINKS[name_part]
		var tip := Vector3.UP * link.x
		var target := sk.global_transform * (sk.get_bone_global_pose(i) * tip)
		var radius := link.y * scale_factor
		var point: Vector3 = _tips.get(i, target)
		var v: Vector3 = _velocities.get(i, Vector3.ZERO)
		v += ((target - point) * 460.0 + Vector3.DOWN * 9.8) * dt
		v *= exp(-18.0 * dt)
		var next := point + v * dt
		var push := arena.ring.ropes.fall_contact(next, radius, reactions)
		for sphere in obstacles:
			var diff := next - Vector3(sphere.x, sphere.y, sphere.z)
			var depth := radius + sphere.w - diff.length()
			if depth > 0.0:
				push += (Vector3.UP if diff.is_zero_approx() else diff.normalized()) * depth
		for box in boxes:
			var separation := box_contact(next, radius, box)
			push += separation * 0.35
			if separation.length_squared() > 0.0:
				_keep_deepest(reactions, box, separation, next)
		next += push.limit_length(0.13)
		next.y = maxf(next.y, floor_y + radius)
		if i == hips:
			var translation := ((next - target) * 0.65).limit_length(0.105) * weight
			sample.shift = base.basis.inverse() * translation
			pose.origin += translation
		# Project back onto a fixed-length bone and limit deviation from
		# the animated joint. Parent corrections propagate to all children.
		var direction := pose.basis.inverse() * (next - pose.origin)
		var turn := Quaternion.IDENTITY
		if direction.length_squared() > 0.000001:
			var delta := Quaternion(Vector3.UP, direction.normalized())
			turn = turn.slerp(delta, weight * minf(1.0, deg_to_rad(link.z) / maxf(delta.get_angle(), 0.001)))
		sample.turns[i] = turn
		pose.basis *= Basis(turn)
		poses[i] = pose
		var solved := pose * tip
		lift = maxf(lift, floor_y + minf(radius, 0.035) - solved.y)
		# A bent spine alone cannot support the back across a prone body.
		# Carry the pelvis up by the remaining vertical overlap.
		if name_part in ["hips", "spine", "chest", "head"]:
			for sphere in obstacles:
				if sphere.y > floor_y + 0.36 or solved.y < sphere.y - 0.10:
					continue
				var horizontal := Vector2(solved.x - sphere.x, solved.z - sphere.z)
				var squared := (radius + sphere.w) ** 2 - horizontal.length_squared()
				if squared > 0.0:
					lift = maxf(lift, minf(0.24, sphere.y + sqrt(squared) - solved.y))
		_tips[i] = solved
		_velocities[i] = ((solved - point) / dt).limit_length(9.0)
	# Carry the whole chain up if a joint limit kept a tip below the mat.
	sample.shift += poses[root].basis.inverse() * Vector3.UP * lift * weight
	for obstacle in reactions:
		var hit: Array = reactions[obstacle]
		var impulse: Vector3 = -hit[0].limit_length(0.10) * weight * dt * 480.0
		if obstacle is CollisionShape3D:
			var body := obstacle.get_parent() as RigidBody3D
			body.apply_impulse(impulse, hit[1] - body.global_position)
		else:
			arena.ring.ropes.react_to_fall(obstacle, hit[1], impulse)


static func _keep_deepest(hits: Dictionary, obstacle: Object, push: Vector3, at: Vector3) -> void:
	if not hits.has(obstacle) or push.length_squared() > hits[obstacle][0].length_squared():
		hits[obstacle] = [push, at]


static func _body_points(w: Wrestler, arena: Match) -> PackedVector4Array:
	var points := PackedVector4Array()
	for other in arena.wrestlers:
		if other == w or not other.is_visible_in_tree():
			continue
		var sk := other.model.skeleton
		for i in sk.get_bone_count():
			var part := String(sk.get_bone_name(i)).get_slice(".", 0)
			if not LINKS.has(part):
				continue
			var link: Vector3 = LINKS[part]
			var pose := sk.global_transform * sk.get_bone_global_pose(i)
			for fraction in [0.25, 0.85]:
				var p := pose.origin + pose.basis.y * link.x * float(fraction)
				points.append(Vector4(p.x, p.y, p.z, link.y * pose.basis.y.length()))
	return points


## Sphere against the oriented collision box, including embedded centres.
static func box_contact(point: Vector3, radius: float, box: CollisionShape3D) -> Vector3:
	var p := box.to_local(point)
	var half := (box.shape as BoxShape3D).size * 0.5
	var diff := p - p.clamp(-half, half)
	if diff.is_zero_approx():
		var gap := half - p.abs()
		var axis := gap.min_axis_index()
		diff[axis] = (radius + gap[axis]) * (-1.0 if p[axis] < 0 else 1.0)
	else:
		diff = diff.normalized() * maxf(0.0, radius - diff.length())
	return box.global_basis * diff
