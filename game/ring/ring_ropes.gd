class_name RingRopes
extends Node3D
## The 12 ring ropes. A tensioned rope pushed at one point forms a "V" running straight
## to the turnbuckles, so each rope is modelled as a contact point plus a damped-spring
## displacement there. Other systems call push() (impulses: bodies hitting ropes) or
## press() (kinematic: a wrestler leaning into the ropes for a rebound).

const SEGMENTS := 24
const RADIAL := 12
const FREQUENCY := 2.6       # Hz, rope wobble
const DAMPING_RATIO := 0.14
const SAG := 0.012
const MAX_DEFLECTION := 0.6
const LEVEL_COLORS := [Color(0.1, 0.25, 0.8), Color(0.92, 0.92, 0.92), Color(0.85, 0.08, 0.1)]  # bottom..top

class Rope:
	var level: int
	var side: int
	var a: Vector3            # turnbuckle ends
	var b: Vector3
	var contact := 0.5        # 0..1 along the rope
	var offset := Vector3.ZERO
	var velocity := Vector3.ZERO
	var pressed := false      # held kinematically this frame
	var mesh := ArrayMesh.new()
	var vertices := PackedVector3Array()
	var cross_section := PackedVector3Array()
	var awake := true

	## Rest point at t (0..1), including a slight sag.
	func rest_point(t: float) -> Vector3:
		return a.lerp(b, t) + Vector3.DOWN * (SAG * 4.0 * t * (1.0 - t))

	## Current point at t.
	func point(t: float) -> Vector3:
		var w := t / contact if t < contact else (1.0 - t) / (1.0 - contact)
		return rest_point(t) + offset * w

	## Closest parameter t and distance from p to the rope's rest line.
	func closest(p: Vector3) -> Vector2:
		var ab := b - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		return Vector2(t, rest_point(t).distance_to(p))

var ropes: Array[Rope] = []
var _radius: float


func setup(spec: Dictionary) -> void:
	var ph: float = spec["post_half"]
	var inset: float = spec["pad_inset"] / sqrt(2.0)
	var mh: float = spec["mat_height"]
	_radius = spec["rope_radius"]
	var e := ph - inset
	var corners := [Vector2(e, e), Vector2(-e, e), Vector2(-e, -e), Vector2(e, -e)]
	var heights: Array = spec["rope_heights"]
	for level in heights.size():
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://ring/rope.gdshader")
		mat.set_shader_parameter("color", LEVEL_COLORS[level % LEVEL_COLORS.size()])
		mat.set_shader_parameter("scuffs", Surfaces.LEATHER)
		for side in 4:
			var r := Rope.new()
			r.level = level
			r.side = side
			var a2: Vector2 = corners[side]
			var b2: Vector2 = corners[(side + 1) % 4]
			var y: float = mh + heights[level]
			r.a = Vector3(a2.x, y, a2.y)
			r.b = Vector3(b2.x, y, b2.y)
			var mi := MeshInstance3D.new()
			mi.mesh = r.mesh
			mi.material_override = mat
			add_child(mi)
			ropes.append(r)
			_build_mesh(r)


## Use the actual cable endpoints and sag for a springboard foot plant.
func top_point(at: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var distance := INF
	for r in ropes:
		if r.level == 2:
			var c := r.closest(at)
			if c.y < distance:
				distance = c.y
				best = r.rest_point(c.x)
	return best


## Deflect ropes near `point` by `impulse` (m/s), falling off over `radius` metres.
func push(point: Vector3, impulse: Vector3, radius: float = 0.6) -> void:
	for r in ropes:
		var c := r.closest(point)
		if c.y >= radius:
			continue
		var f := 1.0 - c.y / radius
		_move_contact(r, c.x)
		r.velocity += impulse * f * f
		r.awake = true


## A landing sends a short vertical pulse through the ring. Distance is
## measured along the canvas. The lower cables pick up more of the vibration.
func canvas_impact(at: Vector3, strength: float) -> void:
	for r in ropes:
		if r.pressed:
			continue
		var contact := r.closest(at).x
		var delta := r.rest_point(contact) - at
		delta.y = 0.0
		var falloff := 1.0 - smoothstep(0.0, 2.3 + strength * 2.1, delta.length())
		if falloff < 0.08:
			continue
		_move_contact(r, contact)
		var impulse := strength * falloff * (1.0 - 0.2 * r.level)
		r.velocity += (delta.normalized() * 0.43 + Vector3.DOWN) * impulse
		r.awake = true


## Hold ropes near `point` displaced by `offset` this frame (e.g. a wrestler leaning
## back into them). Released ropes spring back on their own.
func press(point: Vector3, offset: Vector3, radius: float = 0.6) -> void:
	for r in ropes:
		var c := r.closest(point)
		if c.y >= radius:
			continue
		var f := 1.0 - c.y / radius
		_move_contact(r, c.x)
		r.offset = offset.limit_length(MAX_DEFLECTION) * f
		r.velocity = Vector3.ZERO
		r.pressed = true
		r.awake = true


func _move_contact(r: Rope, t: float) -> void:
	t = clampf(t, 0.1, 0.9)
	if r.offset.length() < 0.02:
		r.contact = t
	else:
		r.contact = lerpf(r.contact, t, 0.3)


func _physics_process(delta: float) -> void:
	var omega := TAU * FREQUENCY
	var k := omega * omega
	var c := 2.0 * DAMPING_RATIO * omega
	for r in ropes:
		if not r.awake:
			continue
		if r.pressed:
			r.pressed = false
		else:
			# semi-implicit Euler, substepped for stability
			var steps := 4
			var dt := delta / steps
			for _s in steps:
				r.velocity += (-k * r.offset - c * r.velocity) * dt
				r.offset += r.velocity * dt
			r.offset = r.offset.limit_length(MAX_DEFLECTION)
			if r.offset.length_squared() < 1e-8 and r.velocity.length_squared() < 1e-6:
				r.offset = Vector3.ZERO
				r.velocity = Vector3.ZERO
				r.awake = false
		_update_vertices(r)
		r.mesh.surface_update_vertex_region(0, 0, r.vertices.to_byte_array())


## Store the bend point and displacement. Velocities and held contacts stay live.
func capture_pose() -> PackedVector4Array:
	var pose := PackedVector4Array()
	for r in ropes:
		pose.append(Vector4(r.offset.x, r.offset.y, r.offset.z, r.contact))
	return pose


func show_pose(pose: PackedVector4Array) -> void:
	for i in ropes.size():
		var r := ropes[i]
		var v := pose[i]
		var offset := Vector3(v.x, v.y, v.z)
		if r.offset == offset and is_equal_approx(r.contact, v.w):
			continue
		r.offset = offset
		r.contact = v.w
		_update_vertices(r)
		r.mesh.surface_update_vertex_region(0, 0, r.vertices.to_byte_array())


## Keep the mesh and index buffer when a landing wakes all twelve ropes.
## Only the centre of each cross section changes during the spring motion.
func _update_vertices(r: Rope) -> void:
	for i in SEGMENTS + 1:
		var centre := r.point(float(i) / SEGMENTS)
		for j in RADIAL + 1:
			r.vertices[i * (RADIAL + 1) + j] = centre + r.cross_section[j]


func _build_mesh(r: Rope) -> void:
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var along := (r.b - r.a).normalized()
	var length := r.a.distance_to(r.b)
	var side := along.cross(Vector3.UP).normalized()
	var ring := RADIAL + 1          # the tape's seam needs its first column of vertices twice
	for j in ring:
		var ang := TAU * j / RADIAL
		var n := Vector3.UP * cos(ang) + side * sin(ang)
		r.cross_section.append(n * _radius)
	for i in SEGMENTS + 1:
		for j in ring:
			normals.append(r.cross_section[j] / _radius)
			tangents.append_array([along.x, along.y, along.z, 1.0])
			uvs.append(Vector2(length * i / SEGMENTS, float(j) / RADIAL))
	r.vertices.resize((SEGMENTS + 1) * ring)
	_update_vertices(r)
	for i in SEGMENTS:
		for j in RADIAL:
			var a := i * ring + j
			indices.append_array([a, a + ring, a + 1, a + 1, a + ring, a + ring + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = r.vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	r.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	r.mesh.custom_aabb = r.mesh.get_aabb().grow(MAX_DEFLECTION)


## Test both halves of each displaced cable. Keep one reaction per cable
## so a broad back cannot deliver a dozen impulses in one physics tick.
func fall_contact(p: Vector3, radius: float, hits: Dictionary) -> Vector3:
	var push := Vector3.ZERO
	for r in ropes:
		if r.closest(p).y > radius + MAX_DEFLECTION + _radius:
			continue
		var bend := r.point(r.contact)
		var a := Geometry3D.get_closest_point_to_segment(p, r.a, bend)
		var b := Geometry3D.get_closest_point_to_segment(p, bend, r.b)
		var near := a if p.distance_squared_to(a) < p.distance_squared_to(b) else b
		var diff := p - near
		var depth := radius + _radius - diff.length()
		if depth > 0.0:
			var correction := (Vector3.UP if diff.is_zero_approx() else diff.normalized()) * depth
			push += correction
			ContactFall._keep_deepest(hits, r, correction, near)
	return push


func react_to_fall(r: Rope, at: Vector3, impulse: Vector3) -> void:
	if not r.pressed:
		_move_contact(r, r.closest(at).x)
		r.velocity += impulse
		r.awake = true
