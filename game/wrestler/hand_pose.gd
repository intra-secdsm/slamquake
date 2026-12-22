class_name HandPose
extends SkeletonModifier3D
## Closes the outer finger joints along with the hand. The animations only curl two bones per hand,
## "fingers" and "thumb"; the joints beyond them bend by a share of that, so a curled hand is a fist.

const FINGERS := {"index": 0.92, "middle": 1.0, "ring": 1.04, "pinky": 1.08, "thumb": 1.0}
const SHARES := [1.12, 0.72]        # of the curl, at the middle and the outer joint
const LIMITS := [1.85, 1.25]        # radians

class Joint:
	var bone: int
	var rest: Quaternion
	var axis: Vector3       # in the bone's own space
	var share: float
	var limit: float
	var side: int           # index into _curls


## The thumb folds across the curled fingers: little at its root, then over them.
const THUMB_ROOT := 0.40
const THUMB_SHARES := [1.75, 1.0]
const THUMB_LIMITS := [1.45, 0.85]

var _joints: Array[Joint] = []
var _drivers: Array[Joint] = []


func _ready() -> void:
	var sk := get_skeleton()
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var palm := Vector3(-0.64 * s, -0.76, 0.0).normalized()
		var reach := Vector3(0.765 * s, -0.642, 0.05).normalized()      # towards the fingertips
		var front := Vector3(0, 0, 1)                                    # the thumb's side
		var across := (reach * 0.72 + palm * 0.62 + front * 0.30).cross(reach * 0.25 + palm * 0.45 - front * 0.85).normalized()
		for driver: String in ["fingers", "thumb"]:
			_drivers.append(_joint(sk, "%s.%s" % [driver, side], palm))
		for finger: String in FINGERS:
			var thumb := finger == "thumb"
			for i in 2:
				var j := _joint(sk, "%s_%d.%s" % [finger, i + 2, side], palm)
				if j.bone < 0:
					continue
				if thumb:
					j.axis = sk.get_bone_global_rest(j.bone).basis.orthonormalized().inverse() * across
				j.share = THUMB_SHARES[i] if thumb else SHARES[i] * float(FINGERS[finger])
				j.limit = THUMB_LIMITS[i] if thumb else LIMITS[i]
				j.side = _drivers.size() - (1 if thumb else 2)
				_joints.append(j)


static func _joint(sk: Skeleton3D, bone_name: String, palm: Vector3) -> Joint:
	var j := Joint.new()
	j.bone = sk.find_bone(bone_name)
	if j.bone >= 0:
		var frame := sk.get_bone_global_rest(j.bone).basis.orthonormalized()
		j.rest = sk.get_bone_rest(j.bone).basis.get_rotation_quaternion()
		j.axis = frame.inverse() * frame.y.cross(palm).normalized()
	return j


func _process_modification() -> void:
	var sk := get_skeleton()
	var curls: Array[float] = []
	for i in _drivers.size():
		var d := _drivers[i]
		var turn := d.rest.inverse() * sk.get_bone_pose_rotation(d.bone)
		var curl := wrapf(2.0 * atan2(Vector3(turn.x, turn.y, turn.z).dot(d.axis), turn.w), -PI, PI)
		curls.append(curl)
		if i % 2 == 1 and curl > 0.0:
			sk.set_bone_pose_rotation(d.bone, d.rest * Quaternion(d.axis, curl * THUMB_ROOT))
	for j in _joints:
		sk.set_bone_pose_rotation(j.bone, j.rest * Quaternion(j.axis, clampf(curls[j.side] * j.share, -0.25, j.limit)))
