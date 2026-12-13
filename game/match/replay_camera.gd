class_name ReplayCamera
extends Camera3D
## Look across the grapple, from the side with more room inside the ropes.
## Both roots can coincide during a throw, so follow the animated bodies.

var _focus: Vector3
var _distance: float
var _side := Vector3.ZERO


func choose_side(attacker: Transform3D, referee: Transform3D, pin: bool) -> void:
	_side = attacker.basis.z.cross(Vector3.UP).normalized()
	var avoid := referee.origin - attacker.origin if pin else attacker.origin
	if _side.dot(avoid) > 0:
		_side = -_side


func frame(subjects: Array, pin: bool, progress: float, dt: float) -> void:
	if subjects.is_empty():
		return
	var a: Wrestler = subjects[0]
	var low := a.global_position
	var high := low
	for w: Wrestler in subjects:
		var sk := w.model.skeleton
		for bone in ["head", "chest", "root"]:
			var p := sk.to_global(sk.get_bone_global_pose(sk.find_bone(bone)).origin)
			low = low.min(p)
			high = high.max(p)
	var target := (low + high) * 0.5 + Vector3.UP * 0.12
	var span := high - low
	var distance := maxf(4.45 if pin else 3.55, maxf(span.y + 1.85, span.length() + 1.15))
	var blend := 1.0 - exp(-9.0 * dt)
	if _side == Vector3.ZERO:
		_side = a.facing().cross(Vector3.UP).normalized()
	if _distance == 0.0:
		blend = 1.0
		fov = 47.0
	_focus = _focus.lerp(target, blend)
	_distance = lerpf(_distance, distance, blend)
	var tilt := 0.82 if pin else lerpf(0.20, 0.44, progress)
	var side := _side.rotated(Vector3.UP, lerpf(-0.32, 0.24, progress))
	var eye := side * cos(tilt) + Vector3.UP * sin(tilt)
	look_at_from_position(_focus + eye * _distance, _focus)
