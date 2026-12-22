extends GutTest

const DT := 1.0 / 60.0

var ring: Ring


func before_each() -> void:
	ring = Ring.new()
	add_child_autofree(ring)


func test_spec_loaded() -> void:
	assert_almost_eq(Ring.canvas_height(), 1.15, 0.001)
	assert_eq(Ring.spec()["rope_heights"].size(), 3)


func test_inside_outside() -> void:
	assert_true(Ring.is_inside(Vector3(0, 0, 0)))
	assert_true(Ring.is_inside(Vector3(2.5, 0, -2.5)))
	assert_false(Ring.is_inside(Vector3(3.2, 0, 0)))
	assert_false(Ring.is_inside(Vector3(0, 0, -5)))


func test_corners_are_inside_near_posts() -> void:
	for i in 4:
		var c := Ring.corner(i)
		assert_true(Ring.is_inside(c))
		assert_gt(absf(c.x), 2.0)
		assert_gt(absf(c.z), 2.0)


func test_twelve_ropes() -> void:
	assert_eq(ring.ropes.ropes.size(), 12)


func _outward(p: Vector3) -> Vector3:
	return Vector3(p.x, 0, p.z).normalized()


func _rope_at(level: int, side: int) -> RingRopes.Rope:
	for r in ring.ropes.ropes:
		if r.level == level and r.side == side:
			return r
	return null


func test_push_deflects_only_nearby_ropes_and_settles() -> void:
	var top := _rope_at(2, 0)
	var mid_point := top.rest_point(0.5)
	ring.ropes.push(mid_point, _outward(mid_point) * 3.0)
	for i in 8:
		ring.ropes._physics_process(DT)
	assert_gt(top.point(0.5).distance_to(mid_point), 0.1, "pushed rope deflects visibly")
	assert_false(_rope_at(0, 0).awake, "bottom rope is out of reach")
	assert_false(_rope_at(2, 2).awake, "opposite side untouched")
	for i in 600:
		ring.ropes._physics_process(DT)
	assert_false(top.awake, "rope settled")
	assert_almost_eq(top.point(0.5).distance_to(mid_point), 0.0, 0.001)


func test_rope_ends_stay_on_turnbuckles() -> void:
	var r := _rope_at(1, 1)
	ring.ropes.push(r.rest_point(0.3), _outward(r.rest_point(0.3)) * 4.0)
	for i in 5:
		ring.ropes._physics_process(DT)
	assert_eq(r.point(0.0), r.rest_point(0.0))
	assert_eq(r.point(1.0), r.rest_point(1.0))


func test_press_holds_then_springs_back() -> void:
	var r := _rope_at(2, 3)
	var p := r.rest_point(0.5)
	for i in 30:
		ring.ropes.press(p, _outward(p) * 0.35)
		ring.ropes._physics_process(DT)
	assert_almost_eq(r.point(0.5).distance_to(p), 0.35, 0.01, "held at the pressed depth")
	ring.ropes._physics_process(DT)
	ring.ropes._physics_process(DT)
	assert_lt(r.point(0.5).distance_to(p), 0.35, "released rope starts returning")


func test_canvas_and_print_share_the_same_scale() -> void:
	var mesh := ring.find_child("ring", true, false) as MeshInstance3D
	var cloths := 0
	for i in mesh.mesh.get_surface_count():
		if mesh.mesh.surface_get_material(i).resource_name == "canvas":
			cloths += 1
			var mat := mesh.get_active_material(i) as ShaderMaterial
			assert_eq(mat.shader.resource_path, "res://ring/canvas.gdshader")
			assert_eq(mat.get_shader_parameter("half_width"), Ring.canvas_half())
			assert_not_null(mat.get_shader_parameter("ink"), "the print is dyed into the cloth itself")
	assert_eq(cloths, 1, "the cloth and its print move as one surface")


func test_every_generated_material_has_a_finish() -> void:
	for path in ["ring", "props", "arena", "arena_gym", "arena_underground", "arena_beach", "arena_spectacular"]:
		var scene: Node = load("res://assets/generated/%s.glb" % path).instantiate()
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var stuff := mesh.mesh.surface_get_material(i).resource_name
				assert_true(stuff == "canvas" or Surfaces.MADE_OF.has(stuff) or Surfaces.LIVE.has(stuff), "%s uses the material %s" % [path, stuff])
		scene.free()


func test_mat_pulse_falls_off_up_the_ropes_and_leaves_pressed_ropes_alone() -> void:
	var low := _rope_at(0, 0)
	var mid := _rope_at(1, 0)
	var high := _rope_at(2, 0)
	var at := low.rest_point(0.45)
	at.y = Ring.canvas_height()
	ring.ropes.press(mid.rest_point(0.45), Vector3.BACK * 0.35, 0.25)
	ring.ropes.canvas_impact(at, 1.0)
	assert_eq(mid.velocity, Vector3.ZERO)
	assert_lt(low.velocity.y, high.velocity.y)
	assert_lt(high.velocity.y, 0.0)
	assert_eq(_rope_at(0, 2).velocity, Vector3.ZERO, "ordinary falls only shake nearby ropes")
	for i in 6:
		ring.ropes._physics_process(DT)
	assert_gt(low.offset.length(), 0.025)
	assert_eq(low.point(0.0), low.a)
	assert_eq(low.point(1.0), low.b)
	for i in 360:
		ring.ropes._physics_process(DT)
	assert_false(low.awake)
	assert_eq(low.offset, Vector3.ZERO)


func test_canvas_compresses_under_contact_rebounds_and_sleeps() -> void:
	var centre := Vector3.UP * Ring.canvas_height()
	ring.land(centre, 2.0)
	for i in 3:
		ring._physics_process(DT)
	var bottom := ring.surface_offset(centre)
	assert_between(bottom, -0.121, -0.10)
	assert_lt(absf(ring.surface_offset(centre + Vector3.RIGHT * 2.0)), 0.002)
	var compressed := ring.canvas_pose
	for i in 7:
		ring._physics_process(DT)
	assert_gt(ring.surface_offset(centre), 0.02)
	for i in 30:
		ring._physics_process(DT)
	assert_eq(ring.surface_offset(centre), 0.0)
	assert_false(ring.is_physics_processing())
	ring.show_canvas(compressed)
	assert_almost_eq(ring.surface_offset(centre), bottom, 0.001)


func test_only_in_ring_landings_flex_the_mat_and_the_edge_is_fixed() -> void:
	var at := Vector3.UP * Ring.canvas_height()
	ring.land(at, 0.8)
	ring.land(Vector3.ZERO, 2.0)
	ring.land(at + Vector3.RIGHT * 3.2, 2.0)
	assert_false(ring.is_physics_processing())
	ring.land(at + Vector3.RIGHT * 2.95, 2.0)
	ring.land(at + Vector3.LEFT, 1.25)
	ring._physics_process(0.05)
	assert_lt(ring.surface_offset(at + Vector3.RIGHT * 2.95), -0.05)
	assert_lt(ring.surface_offset(at + Vector3.LEFT), -0.05)
	assert_eq(ring.surface_offset(at + Vector3.RIGHT * Ring.canvas_half()), 0.0)
