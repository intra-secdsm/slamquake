class_name BroadcastCamera
extends Camera3D
## Hard-cam style camera: looks across the ring from the +Z side, keeps every
## tracked wrestler framed, eases smoothly, and can shake on big impacts. For
## finishers it cuts to a move-specific shot of the pair.

const LIVE_FOV := 42.0
const RING_PITCH := 0.36
@export var base_distance := 5.0
@export var follow_speed := 3.5

var targets: Array[Node3D] = []
var _focus := Vector3(0, 2.0, 0)
var _distance := 8.0
var _pitch := RING_PITCH
var _fill := SpotLight3D.new()
var _shake := 0.0
var _rng := RandomNumberGenerator.new()

# Side angle, elevation (degrees) and distance at the setup, windup and
# contact. The middle key is a fraction of the move's own impact time.
const SHOTS := {
	"thunder_bomb": [0.68, Vector3(-20, 14, 3.9), Vector3(-5, -4, 4.2), Vector3(14, 18, 3.2)],
	"volt_shock": [0.48, Vector3(29, 21, 3.7), Vector3(22, 14, 3.4), Vector3(4, 6, 2.9)],
	"iron_drop": [0.75, Vector3(32, 9, 3.9), Vector3(17, -8, 4.1), Vector3(10, 7, 3.3)],
	"quetzal_rana": [0.53, Vector3(-24, 7, 3.5), Vector3(0, 22, 4.4), Vector3(25, 37, 3.8)],
	"checkmate": [0.6, Vector3(24, 28, 3.5), Vector3(8, 16, 3.7), Vector3(-8, 8, 4.1)],
	"wipeout": [0.64, Vector3(-34, 10, 4.3), Vector3(-21, 5, 4.0), Vector3(6, 4, 3.1)],
	"system_crash": [0.52, Vector3(33, 12, 3.7), Vector3(0, 27, 4.2), Vector3(-34, 36, 3.4)],
	"supernova": [0.72, Vector3(-38, 15, 4.2), Vector3(-12, 6, 3.8), Vector3(8, 30, 3.2)],
	"riot_spiral": [0.56, Vector3(-36, 23, 3.8), Vector3(-15, 16, 3.6), Vector3(24, 8, 3.1)],
	"last_chime": [0.68, Vector3(22, 8, 3.7), Vector3(5, -5, 4.6), Vector3(-6, 31, 4.2)],
	"clock_out": [0.60, Vector3(-26, 15, 3.9), Vector3(-12, 5, 3.6), Vector3(9, 29, 3.9)],
	"death_knell": [0.72, Vector3(-28, 12, 4.2), Vector3(-8, -5, 4.6), Vector3(18, 16, 3.9)],
	"full_bloom": [0.57, Vector3(31, 19, 4.0), Vector3(14, 11, 3.9), Vector3(-8, 27, 3.7)],
	"overdrive": [0.59, Vector3(20, 15, 4.3), Vector3(0, 8, 4.5), Vector3(-12, 29, 4.5)],
	"hammer_fall": [0.68, Vector3(-32, 11, 4.1), Vector3(-18, 4, 4.4), Vector3(9, 25, 3.9)],
	"cold_front": [0.69, Vector3(27, 10, 4.4), Vector3(6, 4, 4.5), Vector3(-12, 32, 4.5)],
}
var _shot: Array
var _impact := 0.0
var _elapsed := 0.0
var _centre := Vector3.ZERO
var _cine: Array = []
var _cine_left := 0.0
var _cine_angle := 0.0
var _cine_blend := 0.0
var _follow: Node3D
var _partner: Node3D
var _stage_time := 0.0
var _stage_length := 0.0


func _ready() -> void:
	fov = LIVE_FOV
	# A soft camera light fills the dark corners beyond the overhead rig.
	_fill.spot_angle = 36.0
	_fill.spot_range = 13.0
	_fill.light_volumetric_fog_energy = 0.0
	_fill.light_energy = 0.0
	add_child(_fill)
	_snap()


## Close-up on `subjects` viewed side-on to `facing` (from the hard-cam side).
func cinematic(subjects: Array, facing: Vector3, move: Dictionary) -> void:
	_cine = subjects.filter(func(n: Variant) -> bool: return n is Node3D)
	if _cine.is_empty():
		return
	var side := facing.cross(Vector3.UP)
	if side.z < 0.0:
		side = -side
	_cine_angle = atan2(side.x, side.z)
	_shot = SHOTS[move.id]
	_impact = move.events.impact
	_elapsed = 0.0
	_centre = _cine[0].global_position + Vector3.UP
	_cine_left = float(move.length) + 0.3
	_cine_blend = 0.0


## Sweep across the stage, then push in for a low tracking shot down the ramp.
## Aim between both members of a team. Cutting back to the ring clears both targets.
func follow(target: Node3D, stage_length := 0.0, partner: Node3D = null) -> void:
	_follow = target
	_partner = partner
	_stage_time = 0.0
	_stage_length = stage_length
	if target:
		_fill.light_energy = 0.0
		fov = 50.0
		_frame_entrance()
	else:
		_snap()


func _frame_entrance() -> void:
	var feet := _follow.global_position
	if _partner:
		feet = feet.lerp(_partner.global_position, 0.5)
	var pose := smoothstep(0.0, _stage_length, _stage_time) if _stage_length > 0.0 else 1.0
	var walk := smoothstep(0.0, 1.55, _stage_time - _stage_length)
	var start := Vector3(-2.1, 3.4, 9.4)
	var end := Vector3(0.55, 1.05, 8.0)
	var tracking := Vector3(1.05, 0.88, 3.9 if _partner else 3.15)
	var offset := start.lerp(end, pose).lerp(tracking, walk)
	var aim := Vector3(0.0, lerpf(3.05, 2.82, pose), 0.0)
	aim = aim.lerp(Vector3(-0.32, 1.1, 0), walk)
	# Leave room for the team's longer nameplate on the lower left.
	if _partner:
		aim.x -= lerpf(1.38, 0.32, walk)
		offset.z += (1.0 - walk) * 0.65
	look_at_from_position(feet + offset, feet + aim)


func in_cinematic() -> bool:
	return _cine_left > 0.0


func end_cinematic() -> void:
	_cine_left = 0.0


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _snap() -> void:
	_update(1.0)


func _process(delta: float) -> void:
	if _follow:
		if not is_instance_valid(_follow):
			_follow = null
		else:
			_stage_time += delta
			_frame_entrance()
			return
	_update(1.0 - exp(-delta * follow_speed))
	if _cine_left > 0.0:
		_cine_left -= delta
		_cine_blend = minf(1.0, _cine_blend + delta * 6.0)
		_elapsed += delta
	else:
		_cine_blend = maxf(0.0, _cine_blend - delta * 2.5)
	if _cine_blend > 0.0:
		_apply_cinematic(delta)
	if Settings.reduce_shake:
		_shake = 0.0
	if _shake > 0.0:
		h_offset = _rng.randf_range(-1, 1) * _shake * 0.08
		v_offset = _rng.randf_range(-1, 1) * _shake * 0.08
		_shake = move_toward(_shake, 0.0, delta * 4.0)
	else:
		h_offset = 0.0
		v_offset = 0.0


func _update(t: float) -> void:
	if targets.is_empty():
		return
	# Keep the same horizontal camera axis for camera-relative controls.
	# Fit vertical and horizontal extents separately, including depth toward
	# the camera. A pair near the barricade can be close together but still
	# need a wider view than a pair on the canvas.
	var points := PackedVector3Array()
	var floor_weight := 0.0
	var high_spot := false
	for n in targets:
		var feet := n.global_position
		var top := feet + Vector3.UP * 2.1
		floor_weight = maxf(floor_weight, 1.0 - smoothstep(0.0, Ring.canvas_height(), feet.y))
		if n is Wrestler:
			top = feet + Vector3.UP * 2.1 * n.model_scale()
			# Root motion keeps the actor at the ropes through the impact.
			# Include the animated landing while the floor or mat is still ahead.
			if (n.state == Wrestler.State.FALL_OUT and n._root_anim == "apron_fall") or \
					(n.state == Wrestler.State.PAIRED and n._anim in ["apron_pull_d", "apron_suplex_d"]):
				var end: Dictionary = n._root_info(n._anim, "root_end")
				var land: Transform3D = n.global_transform * Grapples.root_xform(end, n.model_scale())
				points.append(land.origin)
				high_spot = true
				top.y += 0.9
				if Ring.is_outside(land.origin):
					floor_weight = 1.0
			elif n.state in [Wrestler.State.CLIMB, Wrestler.State.PERCH, Wrestler.State.DIVE]:
				high_spot = true
				# Lead the arc early and retain the landing even on a missed dive.
				if n.state == Wrestler.State.DIVE:
					points.append(Vector3(n._dive_to.x, 0.0 if n.outside else Ring.canvas_height(), n._dive_to.z))
					if n.outside:
						floor_weight = 1.0
					top = feet + Vector3.UP * 1.2
				else:
					top.y = Ring.canvas_height() + 1.28 + 2.3 * n.model_scale()
		points.append(feet)
		points.append(top)
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var centre := bounds.get_center()
	_focus = _focus.lerp(centre, t)
	# Look down over the apron when the fight moves to the floor.
	var tilt := lerpf(RING_PITCH, 0.59, floor_weight)
	if centre.z < 0.0:
		tilt += 0.38 * floor_weight * smoothstep(0.0, 3.5, -centre.z)
	else:
		# Look over the front barricade, particularly on grounded attacks.
		tilt += 0.52 * floor_weight * smoothstep(3.6, 5.8, centre.z)
	_fill.light_energy = 3.5 * smoothstep(5.0, 7.0, Vector2(_focus.x, _focus.z).length())
	_pitch = lerpf(_pitch, tilt, t)
	var back := Vector3(0, sin(_pitch), cos(_pitch))
	var up := Vector3(0, back.z, -back.y)
	var viewport := get_viewport().get_visible_rect().size
	var half_y := tan(deg_to_rad(LIVE_FOV * 0.5))
	var half_x := half_y * viewport.aspect()
	var required := base_distance
	for point in points:
		var offset := point - _focus
		var depth := offset.dot(back)
		var across := (absf(offset.x) + 0.65) / (half_x * 0.87)
		var vertical := (absf(offset.dot(up)) + 0.28) / (half_y * 0.77)
		required = maxf(required, depth + maxf(across, vertical))
	# Pull back quickly for a save or dive, ease in after the landing.
	var desired := maxf(required, base_distance + bounds.size.x * 0.44)
	if high_spot:
		desired += 0.45
	var blend := 1.0 - pow(1.0 - t, 2.5) if desired > _distance else t
	_distance = maxf(required * 0.91, lerpf(_distance, desired, blend))
	look_at_from_position(_focus + back * _distance, _focus)
	fov = LIVE_FOV


func _apply_cinematic(delta: float) -> void:
	# Paired root motion lives on the skeleton until release. Follow both
	# silhouettes, including the boots of an inverted opponent.
	var points := PackedVector3Array()
	for s in _cine:
		if not is_instance_valid(s):
			continue
		if s is Wrestler:
			var sk: Skeleton3D = s.model.skeleton
			for bone in ["hips", "head", "foot.L", "foot.R", "hand.L", "hand.R"]:
				points.append(sk.to_global(PairPose._point(sk, bone)))
		else:
			points.append(s.global_position)
	if points.is_empty():
		end_cinematic()
		return
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	_centre = _centre.lerp(box.get_center(), 1.0 - exp(-delta * 13.0))
	var t := _elapsed / _impact
	var key: float = _shot[0]
	var setup: Vector3 = _shot[1]
	var windup: Vector3 = _shot[2]
	var pose := setup.lerp(windup, smoothstep(0.0, key, t)) if t < key else \
			windup.lerp(_shot[3], smoothstep(key, 1.0, t))
	var yaw := _cine_angle + deg_to_rad(pose.x)
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var pitch := deg_to_rad(pose.y)
	# Rise above the ropes when there isn't room for the dolly inside.
	var lim := float(Ring.spec()["post_half"]) - 0.25
	var room := pose.z
	for axis: int in [0, 2]:
		if absf(dir[axis]) > 0.001:
			room = minf(room, (signf(dir[axis]) * lim - _centre[axis]) / dir[axis])
	var edge := 1.0 - smoothstep(1.65, 3.1, room)
	pitch = lerpf(pitch, 0.82, edge)
	var back := dir * cos(pitch) + Vector3.UP * sin(pitch)
	var to := Transform3D.IDENTITY.looking_at(-back, Vector3.UP)
	var dist := pose.z
	var aspect := get_viewport().get_visible_rect().size.aspect()
	for point in points:
		var rel := (point - _centre) * to.basis
		var extent := maxf(absf(rel.y), absf(rel.x) / aspect)
		dist = maxf(dist, rel.z + (extent + 0.29) / tan(deg_to_rad(23.0)))
	to.origin = _centre + back * dist
	var k := smoothstep(0.0, 1.0, _cine_blend)
	global_transform = global_transform.interpolate_with(to, k)
	fov = lerpf(LIVE_FOV, 52.0, k)
