class_name BroadcastCamera
extends Camera3D
## Hard-cam style camera: looks across the ring from the +Z side, keeps every
## tracked wrestler framed, eases smoothly, and can shake on big impacts. For
## finishers it cuts to a low, slowly orbiting close-up of the pair.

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


## Close-up on `subjects` for `seconds`, viewed side-on to `facing` (from the hard-cam side).
func cinematic(subjects: Array, facing: Vector3, seconds: float) -> void:
	_cine = subjects.filter(func(n: Variant) -> bool: return n is Node3D)
	if _cine.is_empty():
		return
	var side := facing.cross(Vector3.UP)
	if side.z < 0.0:
		side = -side
	_cine_angle = atan2(side.x, side.z) + 0.35
	_cine_left = seconds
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
		_cine_angle += delta * 0.35
	else:
		_cine_blend = maxf(0.0, _cine_blend - delta * 2.5)
	if _cine_blend > 0.0:
		_apply_cinematic()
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


func _apply_cinematic() -> void:
	var c := Vector3.ZERO
	var n := 0
	for s in _cine:
		if is_instance_valid(s):
			c += (s as Node3D).global_position
			n += 1
	if n == 0:
		_cine_left = 0.0
		return
	c = c / n + Vector3.UP * 1.35
	var dir := Vector3(sin(_cine_angle), 0.0, cos(_cine_angle))
	var dist := 3.8
	# stay inside the ropes when the action is in the ring, so they don't block the shot
	var lim := float(Ring.spec()["post_half"]) - 0.3
	if absf(c.x) < lim and absf(c.z) < lim:
		for axis: int in [0, 2]:
			if absf(dir[axis]) > 0.001:
				dist = minf(dist, (signf(dir[axis]) * lim - c[axis]) / dir[axis])
	dist = maxf(dist, 1.6)
	var close := c + dir * dist + Vector3.UP * (-0.3 + (3.8 - dist) * 0.25)
	var k := _cine_blend * _cine_blend * (3.0 - 2.0 * _cine_blend)
	var from := global_transform
	var to := Transform3D.IDENTITY.looking_at(c - close, Vector3.UP)
	to.origin = close
	global_transform = from.interpolate_with(to, k)
	fov = lerpf(42.0, 50.0 + (3.8 - dist) * 9.0, k)
