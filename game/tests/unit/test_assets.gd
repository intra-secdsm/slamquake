extends GutTest
## Generated asset contract: what game code relies on from blender/build.py output.

const EXPECTED_BONES := ["root", "hips", "spine", "chest", "neck", "head",
	"upper_arm.L", "forearm.L", "hand.L", "fingers.L", "thumb.L",
	"thigh.R", "shin.R", "foot.R", "toe.R", "clavicle.R"]

var model: WrestlerModel
var _targets := {}      # mesh -> positions of its blend shapes


func before_each() -> void:
	model = WrestlerModel.new()
	add_child_autofree(model)


## Whether a hairstyle, beard or piece of headgear shows, by the name of its mesh.
func _shows(part: String) -> bool:
	for hair: MeshInstance3D in [model._hair, model._beard]:
		if hair.is_visible_in_tree() and hair.get_meta("style", "") == part:
			return true
	var piece := model.skeleton.find_child(part, true, false) as MeshInstance3D
	return piece != null and piece.is_visible_in_tree()


func test_skeleton_has_shared_rig_bones() -> void:
	assert_eq(model.skeleton.get_bone_count(), 46)
	for b in EXPECTED_BONES:
		assert_gt(model.skeleton.find_bone(b), -1, "bone %s" % b)


## The engine builds shaders and pipelines for whatever material a model brings along, and the first start would wait for
## them, though the game puts its own materials over them. A new model needs the import script, too.
func test_models_are_imported_without_their_materials() -> void:
	for file in ResourceLoader.list_directory("res://assets/generated/"):
		if file.get_extension() != "glb":
			continue
		var scene: Node = load("res://assets/generated/" + file).instantiate()
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var stub := mesh.mesh.surface_get_material(i) as ShaderMaterial
				assert_true(stub != null and stub.shader == null, "%s: %s needs arena/plain_materials.gd as its import script" % [file, mesh.name])
		scene.free()


func test_body_has_blend_shapes_from_manifest() -> void:
	for shape in WrestlerModel.manifest()["blend_shapes"]:
		assert_gt(model.body.find_blend_shape_by_name(shape), -1, "blend shape %s" % shape)


func test_all_manifest_animations_exist_with_loop_flags() -> void:
	var anims: Dictionary = WrestlerModel.manifest()["animations"]
	assert_true(anims.size() >= 3)
	for anim_name in anims:
		assert_true(model.has_animation(anim_name), "animation %s" % anim_name)
		var a := model.anim_player.get_animation(anim_name)
		var want := Animation.LOOP_LINEAR if anims[anim_name]["loop"] else Animation.LOOP_NONE
		assert_eq(a.loop_mode, want, "loop mode of %s" % anim_name)
		assert_almost_eq(a.length, float(anims[anim_name]["length"]), 0.05)


func test_every_move_ends_in_the_pose_its_end_state_starts_from() -> void:
	# The leg drop and the powerslam ended "getup" with the attacker already standing, so the
	# get-up snapped them back to the mat and stood them up a second time.
	var head := model.skeleton.find_bone("head")
	for id: String in Grapples.ALL:
		var mv: Dictionary = Grapples.ALL[id]
		for role: String in ["a", "d"]:
			var end: String = mv.get("end_" + role, "")
			var lying := end in ["getup", "down", "pinned"]
			var standing := end in ["idle", "stun", "tieup", "held", "whipped"]
			if not (lying or standing):
				continue
			var clip: String = String(mv.get("anim", id)) + "_" + role
			model.anim_player.play(clip)
			model.anim_player.seek(model.anim_player.get_animation(clip).length, true)
			await wait_process_frames(2)
			var y := model.skeleton.get_bone_global_pose(head).origin.y
			if lying:
				assert_lt(y, 0.8, "%s: %s ends lying down for its \"%s\" (head at %.2f m)" % [id, clip, end, y])
			else:
				assert_gt(y, 1.2, "%s: %s ends on its feet for its \"%s\" (head at %.2f m)" % [id, clip, end, y])


func test_look_drives_blend_shapes_and_hair() -> void:
	var look := WrestlerLook.new()
	look.mass = 1.0
	look.gut = 0.5
	look.hair_style = "mohawk"
	look.kneepads = false
	model.look = look
	assert_eq(model.body.get_blend_shape_value(model.body.find_blend_shape_by_name("heavy")), 1.0)
	assert_eq(model.body.get_blend_shape_value(model.body.find_blend_shape_by_name("slim")), 0.0)
	assert_eq(model.body.get_blend_shape_value(model.body.find_blend_shape_by_name("gut")), 0.5)
	assert_false(model._garments["kneepads"].visible)
	assert_true(model._garments["boots"].visible)
	assert_true(_shows("mohawk"))


func test_garments_follow_the_look_and_fit_every_build() -> void:
	var look := WrestlerLook.new()
	model.look = look
	assert_false(model._garments["shirt"].visible)
	look.shirt = true
	look.elbowpads = true
	look.wristbands = true
	look.mass = 0.8
	model.look = look
	assert_true(model._garments["shirt"].visible)
	assert_true(model._garments["elbowpads"].visible)
	# only one of the three bands is worn, by the design of the attire
	var bands := 0
	for band in ["wristbands", "guards", "cuffs"]:
		bands += int(model._garments[band].visible)
	assert_eq(bands, 1)
	for garment: String in model._garments:
		var mi: MeshInstance3D = model._garments[garment]
		for shape in ["heavy", "slim", "muscle", "fem"]:
			var i := mi.find_blend_shape_by_name(shape)
			assert_gt(i, -1, "%s fits the %s build" % [garment, shape])
			if i > -1:
				assert_eq(mi.get_blend_shape_value(i), model.body.get_blend_shape_value(model.body.find_blend_shape_by_name(shape)))


## Where the vertices for which `wanted` is true lie on the build that a mesh shows, by their index.
func _on_build(mi: MeshInstance3D, wanted: Callable) -> Dictionary[int, Vector3]:
	var mesh := mi.mesh as ArrayMesh
	var base: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var out: Dictionary[int, Vector3] = {}
	for i in base.size():
		if wanted.call(base[i]):
			out[i] = base[i]
	if not _targets.has(mesh):
		_targets[mesh] = mesh.surface_get_blend_shape_arrays(0).map(func(a: Array) -> PackedVector3Array: return a[Mesh.ARRAY_VERTEX])
	var relative := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	for shape in mi.get_blend_shape_count():
		var weight := mi.get_blend_shape_value(shape)
		if not is_zero_approx(weight):
			var target: PackedVector3Array = _targets[mesh][shape]
			for i in out:
				out[i] += weight * (target[i] if relative else target[i] - base[i])
	return out


func test_boots_and_elbow_pads_go_round_every_wrestler() -> void:
	var looks := {"referee": Roster.referee_look()}
	for entry: Dictionary in Roster.builtin() + Roster.hidden():
		looks[entry["id"]] = entry["look"]
	var faces: PackedInt32Array = model.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var shoulder := model.skeleton.get_bone_global_rest(model.skeleton.find_bone("upper_arm.L")).origin
	var wrist := model.skeleton.get_bone_global_rest(model.skeleton.find_bone("hand.L")).origin
	for id: String in looks:
		var look: WrestlerLook = looks[id]
		model.look = look
		for garment: String in ["boots", "elbowpads"]:
			var worn: MeshInstance3D = model._garments[garment]
			if not worn.visible:
				continue
			var legs := garment == "boots"
			var limb := func(p: Vector3) -> bool: return p.x > 0.0 and (p.y < 0.62 if legs else p.x > 0.33)
			var skin := _on_build(model.body, limb)
			var soup := PackedVector3Array()
			for i in range(0, faces.size(), 3):
				if skin.has(faces[i]) and skin.has(faces[i + 1]) and skin.has(faces[i + 2]):
					soup.append_array([skin[faces[i]], skin[faces[i + 1]], skin[faces[i + 2]]])
			var body := TriangleMesh.new()
			assert_true(body.create_from_faces(soup))
			var piece: PackedFloat32Array = worn.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
			var cloth := _on_build(worn, limb)
			var checked := 0
			var outside := 0
			for i in cloth:
				var p := cloth[i]
				var middle: Vector3
				if legs:        # the leather just under the top edge
					if absf(1.0 - piece[i * 4 + 3]) > 0.5 or p.y > look.boot_top - 0.004 or p.y < look.boot_top - 0.04:
						continue
					middle = Vector3(0.140, p.y, -0.022)
				else:           # away from the hems, which turn in
					var along := (p - shoulder).dot((wrist - shoulder).normalized())
					if absf(along - 0.315) > 0.05:
						continue
					middle = shoulder + (wrist - shoulder).normalized() * along
				checked += 1
				# whatever covers the skin has it on the way to the middle of the limb (short segments miss: use a ray)
				var hit := body.intersect_ray(p, p.direction_to(middle))
				outside += int(not hit.is_empty() and p.distance_to(hit["position"]) < p.distance_to(middle))
			assert_gt(checked, 60, "%s: %s" % [id, garment])
			assert_eq(outside, checked, "%s: skin comes through the %s" % [id, garment])


func test_title_plates_stand_in_front_of_every_stomach() -> void:
	for entry: Dictionary in Roster.builtin() + Roster.hidden():
		model.look = entry["look"]
		model.set_belt(1)
		var fit := model._world_title.material_override as ShaderMaterial
		var reach: PackedFloat32Array = fit.get_shader_parameter("reach")
		var lean: PackedFloat32Array = fit.get_shader_parameter("lean")
		var spine := model.skeleton.get_bone_global_rest(model.skeleton.find_bone("spine")).origin.y
		var plate: PackedVector3Array = model._world_title.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var skin := _on_build(model.body, func(p: Vector3) -> bool: return absf(p.x) < 0.02 and p.z > 0.0 and absf(p.y - spine) < 0.10)
		for up in [-0.07, -0.035, 0.0, 0.035, 0.07]:
			var stomach := 0.0
			for i in skin:
				if absf(skin[i].y - spine - up) < 0.012:
					stomach = maxf(stomach, skin[i].z)
			var gold := 0.0
			for p in plate:
				if absf(p.x) < 0.012 and absf(p.y - up) < 0.012:
					gold = maxf(gold, p.z)
			for i in reach.size():
				gold += reach[i] + lean[i] * float(up)
			assert_gt(gold, stomach + 0.006, "%s: the plate shows %d mm from the middle" % [entry["id"], roundi(1000 * float(up))])


func test_skin_under_a_shirt_stays_inside_it() -> void:
	# The shader draws hidden skin in by up to 24 mm. The cloth itself must not cut into the body by more.
	var shirt: ArrayMesh = model._garments["shirt"].mesh
	var points: PackedVector3Array = shirt.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var skin: PackedVector3Array = model.body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bounds := AABB(points[0], Vector3.ZERO)
	for p in points:
		bounds = bounds.expand(p)
	var chest := AABB(Vector3(0, 1.3, 0), Vector3.ZERO)
	for p in skin:
		if absf(p.y - 1.3) < 0.02 and absf(p.x) < 0.2:
			chest = chest.expand(p)
	assert_gt(bounds.end.z, chest.end.z, "the shirt lies in front of the chest")
	assert_lt(bounds.position.z, chest.position.z, "and behind the back")


func test_title_belt_fills_the_navel_under_the_plate() -> void:
	var belted := model.body.find_blend_shape_by_name("belted")
	var look := WrestlerLook.new()
	model.look = look
	assert_eq(model.body.get_blend_shape_value(belted), 0.0, "no belt, the navel shows")
	model.set_belt(1)
	assert_eq(model.body.get_blend_shape_value(belted), 1.0, "the navel is filled under the plate")
	look.gut = 0.75
	model.look = look
	assert_almost_eq(model.body.get_blend_shape_value(belted), 0.25, 0.001,
		"a gut fills the navel already: the two together fill it once")
	model.set_belt(0)
	assert_eq(model.body.get_blend_shape_value(belted), 0.0, "taking the belt off shows the navel again")


func test_gut_projects_the_whole_navel_onto_the_front_of_the_abdomen() -> void:
	var mesh := model.body.mesh as ArrayMesh
	var base: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var target: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[
		model.body.find_blend_shape_by_name("gut")][Mesh.ARRAY_VERTEX]
	var relative := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	var patch := AABB()
	var count := 0
	for i in base.size():
		if absf(base[i].x) < 0.018 and absf(base[i].y - 1.107) < 0.018 and base[i].z > 0.07:
			var point := target[i] + base[i] if relative else target[i]
			patch = patch.expand(point) if count else AABB(point, Vector3.ZERO)
			count += 1
	assert_gt(count, 0)
	assert_gt(patch.position.z, 0.23, "the navel stays on the front surface")
	assert_lt(patch.size.y, 0.065, "nearby points stay together as the belly grows")


func test_every_hairstyle_and_beard_has_strands() -> void:
	var look := WrestlerLook.new()
	for style: String in look.choices("hair_style"):
		look.hair_style = style
		model.look = look
		if style in ["bald", "buzz", "headguard"]:
			assert_false(model._hair.visible and model._hair.mesh != null, "%s has no strands" % style)
			continue
		assert_true(model._hair.visible, style)
		_check_strands(model._hair, style)
	for style: String in look.choices("facial_hair"):
		look.facial_hair = style
		model.look = look
		assert_eq(model._beard.visible, style != "none", style)
		if style != "none":
			_check_strands(model._beard, style)


func _check_strands(hair: MeshInstance3D, style: String) -> void:
	assert_not_null(hair.mesh, style)
	if hair.mesh == null:
		return
	var arrays := hair.mesh.surface_get_arrays(0)
	for channel in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_COLOR]:
		assert_not_null(arrays[channel], "%s has channel %d" % [style, channel])


func test_belted_shape_only_moves_the_navel() -> void:
	var mesh := model.body.mesh as ArrayMesh
	var base: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var target: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[
		model.body.find_blend_shape_by_name("belted")][Mesh.ARRAY_VERTEX]
	var relative := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	var moved := 0
	var deepest := 0.0
	for i in base.size():
		var d := (target[i] if relative else target[i] - base[i]).length()
		if d > 0.0002:
			moved += 1
			deepest = maxf(deepest, d)
			assert_lt(absf(base[i].x), 0.031, "moved vertex %d is off the navel (%s)" % [i, base[i]])
	assert_gt(moved, 0, "the navel is filled in")
	assert_lt(moved, 400, "only the navel moves")
	assert_lt(deepest, 0.016, "the navel is a shallow dent")


func test_look_drives_the_face_and_the_facial_hair_on_it() -> void:
	var look := WrestlerLook.new()
	look.facial_hair = "beard"
	look.face_jaw = 0.75
	look.face_nose = -0.5
	model.look = look
	assert_eq(model.body.get_blend_shape_value(model.body.find_blend_shape_by_name("face_jaw")), 0.75)
	assert_eq(model.body.get_blend_shape_value(model.body.find_blend_shape_by_name("face_nose")), -0.5,
		"a negative amount runs the shape backwards")
	for shape in WrestlerLook.FACE_SHAPES:
		assert_gt(model.body.find_blend_shape_by_name(shape), -1, "body has %s" % shape)
	var beard := model._beard
	assert_eq(beard.get_blend_shape_value(beard.find_blend_shape_by_name("face_jaw")), 0.75,
		"the beard follows the jaw")


func test_bald_hides_all_hair() -> void:
	var look := WrestlerLook.new()
	look.hair_style = "bald"
	model.look = look
	assert_false(model._hair.visible)
	assert_eq(model._body_mat.get_shader_parameter("scalp"), 0.0, "nor is it painted on the scalp")


func test_quetzal_crest_follows_mask_changes_and_dyes() -> void:
	var original: WrestlerLook = Roster.get_entry(Roster.find("quetzal_neon"))["look"]
	var look := WrestlerLook.from_dict(original.to_dict())
	assert_eq(look.mask, "quetzal")
	assert_eq(look.pattern, "plumage")
	look.hair_style = "mullet"
	model.look = look
	var crest := model.skeleton.find_children("*", "BoneAttachment3D", false, false)
	assert_eq(crest.size(), 1)
	var mount := crest[0] as BoneAttachment3D
	assert_eq(mount.get_bone_idx(), model.skeleton.find_bone("head"))
	var plumes := mount.find_child("plumes", true, false) as MeshInstance3D
	assert_true(plumes.is_visible_in_tree())
	assert_false(_shows("mullet"))
	look.mask = "wings"
	model.apply_look()
	assert_false(plumes.is_visible_in_tree())
	assert_true(_shows("mullet"))
	look.mask = "quetzal"
	look.mask_color = Color.RED
	look.mask_trim = Color.WHITE
	model.apply_look()
	assert_true(plumes.is_visible_in_tree())
	var mat := plumes.material_override as ShaderMaterial
	assert_eq(mat.get_shader_parameter("dye"), Color.RED)
	assert_eq(mat.get_shader_parameter("gold"), Color.WHITE)
	assert_eq(model.skeleton.find_children("*", "BoneAttachment3D", false, false).size(), 1)


func test_overclock_hair_and_optic_can_be_changed_independently() -> void:
	var original: WrestlerLook = Roster.get_entry(Roster.find("overclock"))["look"]
	var look := WrestlerLook.from_dict(original.to_dict())
	assert_eq(look.pattern, "circuit")
	assert_eq(look.hair_style, "surge")
	assert_eq(look.face_paint, "optic")
	model.look = look
	var optic := model.skeleton.find_child("optic", true, false) as MeshInstance3D
	assert_true(optic.is_visible_in_tree())
	assert_true(_shows("surge"))
	look.mask = "quetzal"
	model.apply_look()
	assert_false(optic.is_visible_in_tree())
	assert_false(_shows("surge"))
	look.mask = "none"
	look.face_paint = "cyber"
	model.apply_look()
	assert_true(_shows("surge"))
	assert_false(optic.is_visible_in_tree())
	look.hair_style = "bald"
	look.face_paint = "optic"
	look.paint_color2 = Color.LIME
	model.apply_look()
	assert_false(_shows("surge"))
	assert_true(optic.is_visible_in_tree())
	assert_eq((optic.material_override as ShaderMaterial).get_shader_parameter("light_color"), Color.LIME)
	assert_eq(model.skeleton.find_children("*", "BoneAttachment3D", false, false).size(), 1)


func test_new_roster_looks_round_trip_and_switch_on_one_preview() -> void:
	var looks := {
		"thunder_mack": ["tempest", "storm", "warrior"],
		"zip_volta": ["dynamo", "voltage", "visor"],
		"nova_reyes": ["flare", "supernova", "stardust"],
	}
	for id in looks:
		var preset: WrestlerLook = Roster.get_entry(Roster.find(id))["look"]
		var look := WrestlerLook.from_dict(preset.to_dict())
		assert_eq([look.hair_style, look.pattern, look.face_paint], looks[id], id)
		model.look = look
		for style in ["tempest", "dynamo", "flare", "visor"]:
			assert_eq(_shows(style), style == look.hair_style or style == look.face_paint, style)
		var eyes := model.skeleton.find_child("eyes", true, false) as MeshInstance3D
		var mat := eyes.material_override as ShaderMaterial
		assert_eq(mat.get_shader_parameter("iris_size"), preset.iris_size)
	assert_eq(model.skeleton.find_children("*", "BoneAttachment3D", false, false).size(), 1)


func test_visor_is_independent_of_hair_and_hides_under_a_mask() -> void:
	var look := WrestlerLook.from_dict({"hair_style": "bald", "face_paint": "visor"})
	assert_eq(look.iris_size, 0.34, "old looks retain the original iris size")
	model.look = look
	var visor := model.skeleton.find_child("visor", true, false) as MeshInstance3D
	assert_true(visor.is_visible_in_tree())
	look.hair_style = "flare"
	look.mask = "quetzal"
	model.apply_look()
	assert_false(visor.is_visible_in_tree())
	assert_false(_shows("flare"))
	look.mask = "none"
	look.paint_color = Color.RED
	model.apply_look()
	assert_true(visor.is_visible_in_tree())
	assert_eq((visor.material_override as ShaderMaterial).get_shader_parameter("lens"), Color.RED)
	model.look = WrestlerLook.new()
	assert_false(visor.is_visible_in_tree())
	assert_false(_shows("flare"))


func test_last_five_presets_switch_gear_on_the_same_preview() -> void:
	var designs := {
		"bruno_kessler": ["headguard", "iron", 11],
		"silas_wren": ["gambit", "checkmate", 12],
		"kai_breakwater": ["breaker", "surf", 13],
		"roxy_ravage": ["riot", "havoc", 14],
		"mister_midnight": ["eclipse", "lunar", 15],
		"vesper_crow": ["raven", "cathedral", 16],
		"marisol_vega": ["rosette", "marigold", 17],
		"rex_redline": ["hotrod", "speedway", 18],
		"amara_flint": ["crucible", "magma", 19],
		"lucien_frost": ["glacier", "prism", 20],
	}
	for entry in Roster.builtin() + Roster.hidden():
		if not designs.has(entry.id):
			continue
		var expected: Array = designs[entry.id]
		var look := WrestlerLook.from_dict(entry.look.to_dict())
		assert_eq(look.pattern, expected[1], entry.id)
		model.look = look
		var material := model.body.material_override as ShaderMaterial
		assert_eq(material.get_shader_parameter("pattern_style"), expected[2])
		for spec in designs.values():
			assert_eq(_shows(spec[0]), spec == expected, spec[0])
	assert_eq(model.skeleton.find_children("*", "BoneAttachment3D", false, false).size(), 1)


func test_patchwork_leaves_hair_and_beard_visible_and_shirt_is_independent() -> void:
	var otis := Roster.get_entry(Roster.find("otis_graves"))
	var look := WrestlerLook.from_dict(otis.look.to_dict())
	model.look = look
	var material := model.body.material_override as ShaderMaterial
	assert_eq(material.get_shader_parameter("mask_style"), 6)
	assert_true(material.get_shader_parameter("button_up"))
	assert_true(_shows("stringy"))
	assert_true(_shows("facial_beard"))
	assert_true(model._garments["shirt"].visible)
	look.mask = "none"
	model.apply_look()
	assert_eq(material.get_shader_parameter("mask_style"), 0)
	assert_true(material.get_shader_parameter("button_up"))
	model.look = WrestlerLook.new()
	assert_false(material.get_shader_parameter("button_up"))


func test_eclipse_hides_hair_and_releases_it_when_removed() -> void:
	var look := WrestlerLook.from_dict({"hair_style": "riot", "mask": "eclipse", "face_paint": "visor"})
	model.look = look
	var guard := model.skeleton.find_child("eclipse", true, false) as MeshInstance3D
	assert_not_null(guard)
	if not guard:
		return
	assert_true(guard.is_visible_in_tree())
	for part in ["riot", "visor"]:
		assert_false(_shows(part), part)
	look.mask = "none"
	model.apply_look()
	assert_false(guard.is_visible_in_tree())
	for part in ["riot", "visor"]:
		assert_true(_shows(part), part)


func test_every_audio_file_has_a_license_entry() -> void:
	var listed := {}
	for e: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/licenses.json")):
		listed[e["file"]] = e
		assert_true(e.has("license") and e.has("source") and e.has("author"), "complete entry for %s" % e["file"])
	for dir in ["music", "sfx"]:
		for f in DirAccess.get_files_at("res://assets/audio/" + dir):
			if f.ends_with(".wav"):
				assert_true(listed.has(dir + "/" + f), "%s/%s is in licenses.json" % [dir, f])


func test_prop_meshes_leave_no_scene_behind() -> void:
	Props._parts.clear()        # as on the first request of a run
	var orphans := Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	var chair := Props.mesh_node("chair")
	assert_not_null(chair.mesh)
	chair.free()
	assert_eq(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), orphans,
		"the props scene the meshes were read from is gone")
	for n in ["table", "table_piece_0"]:
		var mi := Props.mesh_node(n)
		assert_not_null(mi.mesh, n)
		mi.free()


func test_combo_knuckles_reach_an_opponents_face_at_the_hit_event() -> void:
	# A level exchange at unit height and a metre apart. The head is just
	# ahead of the fighter's centre and the last arm bone ends at the knuckles.
	var sk := model.skeleton
	var ap := model.anim_player
	var target := Vector3(0, 1.67, 0.9)
	for move in ["jab", "punch"]:
		var strike := Strikes.get_move(move)
		ap.play(move, 0.0)
		ap.seek(strike.hit_time, true)
		var bone := sk.find_bone("fingers.L" if move == "jab" else "fingers.R")
		var knuckles := sk.to_global(sk.get_bone_global_pose(bone).origin)
		assert_lt(knuckles.distance_to(target), 0.10, move)


func test_each_roster_motion_has_a_dedicated_victory_pose() -> void:
	var count := 0
	for clip: String in model.anim_player.get_animation_list():
		if clip.begins_with("entrance_"):
			var victory := "victory_" + clip.trim_prefix("entrance_")
			assert_true(model.has_animation(victory), victory)
			count += 1
	assert_eq(count, Roster.builtin().size() + Roster.hidden().size())


func test_title_meshes_share_one_spine_mount_and_follow_the_look() -> void:
	assert_null(model._belt_mount)
	model.set_belt(1)
	var mount := model._belt_mount
	assert_eq(mount.bone_name, "spine")
	assert_same(mount.get_parent(), model.skeleton)
	assert_true(model._world_title.visible)
	assert_false(model._tag_title.visible)
	assert_ne(model._world_title.mesh, model._tag_title.mesh)
	for title in [model._world_title, model._tag_title]:
		assert_eq(title.mesh.get_surface_count(), 1)
		var bounds: AABB = title.mesh.get_aabb()
		assert_gt(bounds.size.z, 0.25, "strap wraps from centre plate to back")
		assert_gt(bounds.size.y, 0.17, "full height centre plate")
	model.set_belt(2)
	assert_same(model._belt_mount, mount)
	assert_false(model._world_title.visible)
	assert_true(model._tag_title.visible)
	var fit := model._tag_title.material_override as ShaderMaterial
	assert_true(fit.get_shader_parameter("tag"))
	var look := WrestlerLook.new()
	look.mass = -0.5
	look.gut = 0.25
	look.feminine = 1.0
	model.look = look
	var slim: PackedFloat32Array = fit.get_shader_parameter("reach")
	look.mass = 0.5
	model.look = look
	var heavy: PackedFloat32Array = fit.get_shader_parameter("reach")
	assert_gt(heavy[0], slim[0] + 0.01, "the strap goes round a bigger waist")
	model.set_belt(0)
	assert_false(model._world_title.visible)
	assert_false(model._tag_title.visible)


func test_title_finishes_are_independent_between_champions() -> void:
	var partner := WrestlerModel.new()
	partner.set_belt(2)
	add_child_autofree(partner)
	model.set_belt(1)
	assert_true(partner._tag_title.visible)
	assert_ne(partner._tag_title.material_override, model._world_title.material_override)
	assert_false(model._world_title.material_override.get_shader_parameter("tag"))


func test_shout_moves_the_lower_face_and_beard_together() -> void:
	var look := WrestlerLook.new()
	look.facial_hair = "beard"
	model.look = look
	var pose := WrestlerActing.Sample.new()
	pose.face = Vector3(0.92, 0.67, 0.85)
	model.show_acting(pose)
	for mesh: MeshInstance3D in [model.body, model._beard]:
		var shape := mesh.find_blend_shape_by_name("shout")
		assert_gte(shape, 0)
		assert_almost_eq(mesh.get_blend_shape_value(shape), 0.85, 0.001)
	assert_eq(model._eyes_mat.get_shader_parameter("blink"), pose.face.x)
	assert_eq(model._body_mat.get_shader_parameter("expression"), pose.face)


func test_free_ends_follow_head_motion_without_moving_the_beard() -> void:
	var look := WrestlerLook.new()
	look.hair_style = "long"
	look.facial_hair = "goatee"
	model.look = look
	var pose := WrestlerActing.Sample.new()
	pose.swing = Vector3(0.04, 0.01, -0.03)
	model.show_acting(pose)
	assert_gt(model._hair_mat.get_shader_parameter("swing").length(), 0.03)
	assert_ne(model._beard_mat, model._hair_mat)
	assert_lt((model._beard_mat.get_shader_parameter("swing") as Vector3).length() if model._beard_mat.get_shader_parameter("swing") else 0.0, 0.001)
	look.hair_style = "tempest"
	model.look = look
	model.show_acting(pose)
	assert_gt(model._hair_mat.get_shader_parameter("swing").length(), 0.03, "every style has free ends")


func test_head_spring_lags_then_settles_and_resets_at_a_cut() -> void:
	var acting := model.acting
	const STEP := 1.0 / 60.0
	acting.advance(STEP, null, &"", 0.0)
	model.position.x += 0.2
	acting.advance(STEP, null, &"", 0.0)
	assert_gt(acting.sample.swing.length(), 0.01)
	for tick in 90:
		acting.advance(STEP, null, &"", 0.0)
	assert_lt(acting.sample.swing.length(), 0.002)
	model.position.x += 5.0
	acting.advance(STEP, null, &"", 0.0)
	assert_eq(acting.sample.swing, Vector3.ZERO)


func test_mass_adds_girth_without_carving_a_second_navel() -> void:
	var mesh := model.body.mesh as ArrayMesh
	var base: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var target: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[
		model.body.find_blend_shape_by_name("heavy")][Mesh.ARRAY_VERTEX]
	var relative := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	var smallest := INF
	var largest := -INF
	# mean depth added in rings round the navel, outwards
	var sums := PackedFloat32Array([0, 0, 0])
	var counts := PackedInt32Array([0, 0, 0])
	for i in base.size():
		var p := base[i]
		if absf(p.x) < 0.06 and absf(p.y - 1.15) < 0.07 and p.z > 0.075:
			var depth := target[i].z if relative else target[i].z - p.z
			smallest = minf(smallest, depth)
			largest = maxf(largest, depth)
			var ring := mini(int(Vector2(p.x, p.y - 1.144).length() / 0.025), 2)
			sums[ring] += depth
			counts[ring] += 1
	assert_true(is_finite(smallest), "found the front of the abdomen")
	assert_gt(smallest, 0.015)
	assert_lt(largest, 0.065)
	assert_gt(sums[0] / counts[0], sums[1] / counts[1] - 0.001, "mass should add a smooth layer, with no dent at the navel")
	assert_gt(sums[1] / counts[1], sums[2] / counts[2] - 0.001)


func test_shoulder_skin_weights_change_gradually_across_short_edges() -> void:
	var arrays := model.body.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var stride := weights.size() / points.size()
	var worst := 0.0
	var checked := 0
	for i in indices.size():
		var a := indices[i]
		var b := indices[i - 2 if i % 3 == 2 else i + 1]
		var p := points[a]
		if absf(absf(p.x) - 0.21) > 0.085 or absf(p.y - 1.46) > 0.085:
			continue
		if p.distance_to(points[b]) > 0.015:
			continue
		# Compare by bind index since influences on neighbouring vertices can reorder.
		for j in stride:
			var delta := weights[a * stride + j]
			for k in stride:
				if bones[a * stride + j] == bones[b * stride + k]:
					delta -= weights[b * stride + k]
			worst = maxf(worst, delta)
		checked += 1
	assert_gt(checked, 100)
	assert_lt(worst, 0.15, "a short edge must not switch abruptly between chest and arm")


func test_muscle_shape_keeps_adjacent_underarm_vertices_together() -> void:
	var mesh := model.body.mesh as ArrayMesh
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var target: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[
		model.body.find_blend_shape_by_name("muscle")][Mesh.ARRAY_VERTEX]
	var relative := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	var largest := 0.0
	var checked := 0
	for i in indices.size():
		var a := indices[i]
		var b := indices[i - 2 if i % 3 == 2 else i + 1]
		var p := points[a]
		var socket := Vector3(signf(p.x) * 0.204, 1.425, 0)
		if p.distance_to(socket) > 0.095 or p.distance_to(points[b]) > 0.015:
			continue
		var edge := target[a] - target[b]
		if relative:
			edge += p - points[b]
		largest = maxf(largest, edge.length())
		checked += 1
	assert_gt(checked, 100)
	assert_lt(largest, 0.025, "muscle growth must not split short edges across the armpit")


func test_gut_softens_abdominal_definition_without_shrinking_limbs() -> void:
	var look := WrestlerLook.new()
	look.mass = 1.0
	look.muscle = 0.8
	var abs_index := model.body.find_blend_shape_by_name("abdominal_definition")
	var muscle_index := model.body.find_blend_shape_by_name("muscle")
	assert_gte(abs_index, 0)
	for belly in [0.0, 0.5, 1.0]:
		look.gut = belly
		model.look = look
		assert_almost_eq(model.body.get_blend_shape_value(abs_index), 0.8 * (1.0 - float(belly)), 0.001)
		assert_almost_eq(model.body.get_blend_shape_value(muscle_index), 0.8, 0.001)
	var mesh := model.body.mesh as ArrayMesh
	var base: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var target: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[abs_index][Mesh.ARRAY_VERTEX]
	var relative := mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	var moved := 0
	for i in base.size():
		var delta := target[i] if relative else target[i] - base[i]
		if delta.length() < 0.0002:
			continue
		moved += 1
		if absf(base[i].x) > 0.163 or absf(base[i].y - 1.19) > 0.19 or base[i].z < 0.0:
			fail_test("abdominal definition affects a vertex outside the abdomen")
			return
	assert_gt(moved, 10)
