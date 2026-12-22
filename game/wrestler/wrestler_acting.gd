class_name WrestlerActing
extends SkeletonModifier3D
## Visual performance only. Each tick produces a new sample so the replay tape
## can hold it without advancing the live blink, breath or spring clocks.

class Sample:
	var face := Vector3.ZERO       # eyelids, tension, open jaw
	var grit := 0.0                # lips drawn back from clenched teeth
	var gaze := Vector2.ZERO       # where the eyes turn: to the character's left, and up (radians)
	var effort := Vector3.ZERO     # chest expansion, perspiration, fatigue
	var lean := Vector2.ZERO       # forward pitch and lateral stagger
	var swing := Vector3.ZERO      # displacement at the free end, head space

	func blend(other: Sample, weight: float) -> Sample:
		var result := Sample.new()
		result.face = face.lerp(other.face, weight)
		result.grit = lerpf(grit, other.grit, weight)
		result.gaze = gaze.lerp(other.gaze, weight)
		result.effort = effort.lerp(other.effort, weight)
		result.lean = lean.lerp(other.lean, weight)
		result.swing = swing.lerp(other.swing, weight)
		return result


var sample := Sample.new()
var _time := 0.0
var _phase := 0.0
var _blink_at := 0.0
var _pain := 0.0
var _sweat := 0.0
var _fatigue := 0.0
var _last_tip := Vector3.ZERO
var _speed := Vector3.ZERO
var _offset := Vector3.ZERO
var _head: int


func _ready() -> void:
	_head = get_skeleton().find_bone("head")
	# Stagger partners without consuming gameplay random numbers.
	var seed_phase := float(posmod(get_instance_id(), 97)) / 97.0
	_phase = seed_phase * TAU
	_blink_at = 1.1 + seed_phase * 2.8


func impact() -> void:
	_pain = 1.0


func inherit_condition(other: WrestlerActing) -> void:
	_sweat = other.sample.effort.y
	_fatigue = other.sample.effort.z
	_phase = other._phase


func advance(delta: float, w: Wrestler, clip: StringName, position: float) -> void:
	_time += delta
	var next := Sample.new()
	var resting := false
	var exerting := false
	var straining := false
	var shouting := clip.begins_with("victory_") and position > 0.45 and position < 1.5
	if w:
		var wear := clampf(1.0 - w.health / Wrestler.MAX_HEALTH, 0.0, 1.0)
		resting = w.state == Wrestler.State.IDLE
		exerting = w.state in [Wrestler.State.RUN, Wrestler.State.WHIPPED, Wrestler.State.STRIKE,
			Wrestler.State.PAIRED, Wrestler.State.DIVE, Wrestler.State.STOMP, Wrestler.State.GETUP]
		straining = w.state in [Wrestler.State.PAIRED, Wrestler.State.GETUP]
		if w.state != Wrestler.State.ENTRANCE and not w.match_over:
			_sweat = minf(1.0, _sweat + delta * (0.009 if exerting else 0.002))
			_sweat = maxf(_sweat, wear * 0.9)
		_fatigue = move_toward(_fatigue, minf(1.0, wear + (0.24 if exerting else 0.0)), delta * 0.72)
		shouting = (w.state in [Wrestler.State.TAUNT, Wrestler.State.CELEBRATE, Wrestler.State.ENTRANCE]
			and clip == w.move_for("taunt") and position > 0.32 and position < 1.24) or (
			w.state in [Wrestler.State.STRIKE, Wrestler.State.STOMP, Wrestler.State.DIVE]
			and w.state_time > 0.09 and w.state_time < 0.35)
	_phase = fmod(_phase + delta * lerpf(1.95, 5.7, _fatigue), TAU)
	var inhale := 0.5 + 0.5 * sin(_phase)
	var expansion := inhale * lerpf(0.14, 1.0, _fatigue)
	next.effort = Vector3(expansion, _sweat, _fatigue)
	if resting:
		# Feet and root stay planted. A brief loss of balance every few
		# breaths is strongest on the tired idle and tired walk.
		var tired := smoothstep(0.63, 0.98, _fatigue)
		var lurch := pow(maxf(0.0, sin(_time * 2.25)), 5.0) * tired
		next.lean = Vector2(0.095 * tired + 0.13 * lurch - 0.052 * expansion,
			(0.046 * tired + 0.105 * lurch) * sin(_time * 3.2))
	var blink := 1.0 - smoothstep(0.018, 0.102, absf(_time - _blink_at))
	if _time > _blink_at + 0.11:
		_blink_at = _time + 3.2 + 1.1 * sin(_phase + _time * 0.73)
	var tension := maxf(_pain, 0.58 if shouting else 0.17 * _fatigue)
	var jaw := 1.0 if shouting else maxf(_pain * 0.32, _fatigue * (0.15 + 0.33 * (1.0 - inhale)))
	next.face = Vector3(maxf(blink, maxf(_pain, 0.64 * _fatigue)),
		lerpf(sample.face.y, tension, 1.0 - exp(-delta * 24.0)),
		lerpf(sample.face.z, jaw, 1.0 - exp(-delta * 19.0)))
	next.grit = lerpf(sample.grit, maxf(_pain * 0.9, 0.55 if straining else 0.0), 1.0 - exp(-delta * 16.0))
	_pain = move_toward(_pain, 0.0, delta * 2.4)
	_look(next, w, delta)
	_update_swing(next, delta)
	sample = next


## The eyes keep to the opponent, or level and ahead when nobody is in view, however the head is held.
func _look(next: Sample, w: Wrestler, delta: float) -> void:
	var sk := get_skeleton()
	var head := sk.get_bone_global_pose(_head)
	var turn := head.basis.orthonormalized() * sk.get_bone_global_rest(_head).basis.orthonormalized().inverse()
	var ways: Array[Vector3] = [Vector3.BACK]
	var other := w.nearest_opponent() if w else null
	if other and other.model and other.model.skeleton:
		var face := other.model.skeleton.global_transform * other.model.skeleton.get_bone_global_pose(_head) * Vector3(0, 0.12, 0)
		ways.push_front(sk.global_transform.affine_inverse() * face - head * Vector3(0, 0.12, 0))
	var aim := Vector2.ZERO
	for way in ways:
		var d := turn.inverse() * way
		var yaw := atan2(d.x, d.z)
		var pitch := atan2(d.y, Vector2(d.x, d.z).length())
		if absf(yaw) < 1.1 and absf(pitch) < 1.0:
			aim = Vector2(clampf(yaw, -0.45, 0.45), clampf(pitch, -0.35, 0.35))
			break
	next.gaze = sample.gaze.lerp(aim, 1.0 - exp(-delta * 15.0))


func _update_swing(next: Sample, delta: float) -> void:
	# Track a point behind the crown. Translation and head turns both drive
	# the spring. Reset across entrance cuts and other actor teleports.
	var sk := get_skeleton()
	var bone := sk.get_bone_global_pose(_head)
	var head := sk.global_transform * bone
	var tip := head * Vector3(0, 0.18, -0.12)
	var travel := tip - _last_tip
	_last_tip = tip
	if travel.length() > 0.45:
		_offset = Vector3.ZERO
		_speed = Vector3.ZERO
	else:
		_offset -= travel * 0.21
		_speed = (_speed - _offset * 245.0 * delta) * exp(-delta * 14.0)
		_offset = (_offset + _speed * delta).limit_length(0.068)
	next.swing = head.basis.orthonormalized().inverse() * _offset


func _process_modification() -> void:
	if sample.lean == Vector2.ZERO:
		return
	var sk := get_skeleton()
	PairPose._turn(sk, "spine", Vector3.RIGHT, sample.lean.x)
	PairPose._turn(sk, "chest", Vector3.BACK, sample.lean.y)
	PairPose._turn(sk, "head", Vector3.RIGHT, sample.lean.x * 0.46)
