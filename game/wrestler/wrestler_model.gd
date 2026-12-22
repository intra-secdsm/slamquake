class_name WrestlerModel
extends Node3D
## Visual wrestler: the generated skeleton and its animations (wrestler.glb), wearing the generated
## body, face and hair (wrestler_body.glb, or its lighter twin on Low) with a WrestlerLook applied.
## The AnimationPlayer's loop flags come from the generated manifest.

const MODEL_SCENE := preload("res://assets/generated/wrestler.glb")
const BODY := "res://assets/generated/wrestler_body.glb"
const BODY_LOW := "res://assets/generated/wrestler_body_low.glb"     ## the same with a quarter of the triangles, for Low graphics
const BODY_SHADER := preload("res://fx/wrestler_body.gdshader")
const GEAR_SHADER := preload("res://fx/wrestler_gear.gdshader")
const BODY_SHADER_LOW := preload("res://fx/wrestler_body_low.gdshader")
const GEAR_SHADER_LOW := preload("res://fx/wrestler_gear_low.gdshader")
const HAIR_SCENE := preload("res://assets/generated/hair.glb")
const HAIR_SHADER := preload("res://fx/wrestler_hair.gdshader")
const STRANDS := preload("res://assets/generated/textures/hair_strands.png")
const EYES_SHADER := preload("res://fx/wrestler_eyes.gdshader")
const MOUTH_SHADER := preload("res://fx/wrestler_mouth.gdshader")
const LASH_SHADER := preload("res://fx/wrestler_lashes.gdshader")
const CREST_SCENE := preload("res://assets/generated/quetzal_crest.glb")
const CREST_SHADER := preload("res://fx/quetzal_crest.gdshader")
const OVERCLOCK_SCENE := preload("res://assets/generated/overclock.glb")
const OPTIC_SHADER := preload("res://fx/overclock_optic.gdshader")

const BELTS := preload("res://assets/generated/belts.glb")
const BELT_SHADER := preload("res://fx/title_belt.gdshader")
const WAISTS_PATH := "res://assets/generated/belts.json"
const HEADLINERS := preload("res://assets/generated/headliners.glb")
const HEADLINER_SHADER := preload("res://fx/headliners.gdshader")
## The styles worn over a shorn scalp.
const UNDERCUTS := ["buzz", "mohawk", "flattop", "spiky", "surge", "tempest", "dynamo", "riot", "crucible", "glacier"]
## Streaks that don't take the colour of the trim.
const STREAKS := {"surge": Color(0.29, 0.035, 0.73)}
const FULL_COVERS := ["quetzal", "eclipse"]
## Godot's own coarser levels of a mesh weld it across the seams of its textures, which draws a thin line along every
## seam. This bias keeps the full mesh for as long as anyone is in the ring.
const FULL_MESH := 8.0
## Garments with a mesh of their own (blender/wrestle_gen/gear.py).
const GARMENTS := ["boots", "kneepads", "elbowpads", "wristbands", "guards", "cuffs", "shirt"]
## The boots are modelled 0.40 m tall and have a blend shape for each of these heights. It fades out towards the
## heights on either side.
const BOOT_TOPS := {
	"boot_low": Vector3(-9.0, 0.18, 0.34), "boot_short": Vector3(0.18, 0.34, 0.40),
	"boot_tall": Vector3(0.40, 0.45, 0.50), "boot_high": Vector3(0.45, 0.50, 9.0),
}
## Shared by every wrestler's skin and clothes (blender/wrestle_gen/textures.py).
const TEXTURES := {
	"body_mask": preload("res://assets/generated/textures/body_mask.png"),
	"body_mask2": preload("res://assets/generated/textures/body_mask2.png"),
	"cloth_folds": preload("res://assets/generated/textures/cloth_folds.png"),
	"skin_detail": preload("res://assets/generated/textures/skin_detail.png"),
	"cloth_detail": preload("res://assets/generated/textures/cloth_detail.png"),
	"leather_detail": preload("res://assets/generated/textures/leather_detail.png"),
}
const NORMALS_M := preload("res://assets/generated/textures/body_normal_m.png")
const NORMALS_F := preload("res://assets/generated/textures/body_normal_f.png")
const DEFINITION_M := preload("res://assets/generated/textures/body_definition_m.png")
const DEFINITION_F := preload("res://assets/generated/textures/body_definition_f.png")

static var _waists: Dictionary = {}     # what each build adds to a belt

@export var look: WrestlerLook:
	set(value):
		look = value
		if is_node_ready():
			apply_look()

var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var pair_pose: PairPose
static var _bodies: PackedScene     ## BODY or BODY_LOW, whichever was needed last

var acting: WrestlerActing
var contact_fall: ContactFall
var hands: HandPose
var body: MeshInstance3D
var _hair := MeshInstance3D.new()
var _beard := MeshInstance3D.new()
var _garments: Dictionary = {}   # garment -> MeshInstance3D
var _body_mat := ShaderMaterial.new()
var _gear_mat := ShaderMaterial.new()
var _belt := 0                 # championship belt worn (see set_belt)
var _belt_mount: BoneAttachment3D
var _world_title: MeshInstance3D
var _tag_title: MeshInstance3D
var _hair_mat := ShaderMaterial.new()
var _beard_mat := ShaderMaterial.new()
var _eyes_mat := ShaderMaterial.new()
var _mouth_mat := ShaderMaterial.new()
var _lash_mat := ShaderMaterial.new()
var _shaped: Dictionary[String, Array] = {}   # blend shape -> [mesh, index] of every part that has it
var _head_mount: BoneAttachment3D
var _crest: Node3D
var _optic: MeshInstance3D
var _headliners: Dictionary[String, MeshInstance3D] = {}
var _headliner_mat: ShaderMaterial
var _crest_mat: ShaderMaterial
var _model: Node3D
# Clips that end at another arena level (floor, apron, turnbuckle): this model's own copy of each,
# with the root track's index and the untouched source key heights. See _set_absolute_root_height().
var _absolute_root: Array[Dictionary] = []
var _absolute_root_height := 1.0
var _clearance: RagdollFall.ApronClearance
var _high_quality := true


func _ready() -> void:
	_model = MODEL_SCENE.instantiate()
	add_child(_model)
	skeleton = _model.find_child("Skeleton3D", true, false)
	anim_player = _model.find_child("AnimationPlayer", true, false)
	_dress_skeleton()
	pair_pose = PairPose.new()
	pair_pose.player = anim_player
	skeleton.add_child(pair_pose)
	acting = WrestlerActing.new()
	skeleton.add_child(acting)
	hands = HandPose.new()
	skeleton.add_child(hands)
	_choose_shaders()
	for map: String in TEXTURES:
		_paint(map, TEXTURES[map])
	for mat: ShaderMaterial in [_hair_mat, _beard_mat]:
		mat.shader = HAIR_SHADER
		mat.set_shader_parameter("strands", STRANDS)
	_eyes_mat.shader = EYES_SHADER
	_mouth_mat.shader = MOUTH_SHADER
	_lash_mat.shader = LASH_SHADER
	for mi: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		if n == "body":
			body = mi
			mi.material_override = _body_mat
			mi.lod_bias = FULL_MESH
		elif n in GARMENTS:
			_garments[n] = mi
			mi.material_override = _gear_mat
			mi.lod_bias = FULL_MESH
		elif n == "eyes":
			mi.material_override = _eyes_mat
			mi.lod_bias = 16.0
		elif n == "mouth":
			mi.material_override = _mouth_mat
		elif n == "lashes":
			mi.material_override = _lash_mat
			mi.lod_bias = 16.0      # too fine to thin out
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_register_shapes(mi)
	for part: MeshInstance3D in [_hair, _beard]:
		_mount_on_head(part)
		part.material_override = _beard_mat if part == _beard else _hair_mat
		part.lod_bias = _hair_detail()
		part.extra_cull_margin = 0.1
	_setup_animations()
	Settings.changed.connect(_apply_quality)
	if look == null:
		look = WrestlerLook.new()
	apply_look()


static func _hair_detail() -> float:
	return 3.0 if Settings.high_quality else 1.0


func _choose_shaders() -> void:
	_body_mat.shader = BODY_SHADER if _high_quality else BODY_SHADER_LOW
	_gear_mat.shader = GEAR_SHADER if _high_quality else GEAR_SHADER_LOW


## The meshes come in their own file, made for the same skeleton.
func _load_parts() -> Node:
	_high_quality = Settings.high_quality
	var path := BODY if _high_quality else BODY_LOW
	if _bodies == null or _bodies.resource_path != path:
		_bodies = load(path)
	return _bodies.instantiate()


## Change to the meshes of the other quality while the wrestler is on screen.
func _apply_quality() -> void:
	if _high_quality == Settings.high_quality:
		return
	var parts := _load_parts()
	_shaped.clear()
	for mi: MeshInstance3D in parts.find_children("*", "MeshInstance3D", true, false):
		var part := skeleton.get_node(String(mi.name)) as MeshInstance3D
		part.mesh = mi.mesh
		part.skin = mi.skin
		_register_shapes(part)
	parts.free()
	_choose_shaders()
	for part: MeshInstance3D in [_hair, _beard]:
		part.lod_bias = _hair_detail()
		_register_shapes(part)
	apply_look()
	show_acting(acting.sample)


## Move the meshes over to this skeleton.
func _dress_skeleton() -> void:
	var parts := _load_parts()
	for mi in parts.find_children("*", "MeshInstance3D", true, false):
		mi.owner = null
		mi.get_parent().remove_child(mi)
		skeleton.add_child(mi)
	parts.free()


# Follow the rendered hips, including paired root motion and replay seeks.
# Only shift the mesh. The wrestler's body and collision stay on the plane.
func _process(_delta: float) -> void:
	var w := get_parent() as Wrestler
	if not w or not w.ring:
		return
	var pose := w.ring.canvas_pose
	if pose[0].w == 0.0 and pose[1].w == 0.0:
		if position.y != 0.0:
			position.y = 0.0
		return
	var hips := skeleton.to_global(PairPose._point(skeleton, "hips"))
	var above := hips.y - position.y - Ring.canvas_height()
	position.y = w.ring.surface_offset(hips) * (1.0 - smoothstep(0.48, 1.35, above))


func _physics_process(delta: float) -> void:
	var wrestler := get_parent() as Wrestler
	if anim_player.speed_scale == 0.0 or (wrestler and not wrestler.is_physics_processing()):
		return
	var clip := anim_player.current_animation
	acting.advance(delta, wrestler, clip, anim_player.current_animation_position if clip != "" else 0.0)
	show_acting(acting.sample)


func show_acting(pose: WrestlerActing.Sample) -> void:
	acting.sample = pose
	_body_mat.set_shader_parameter("expression", pose.face)
	_paint("effort", pose.effort)
	# the lids follow the eyes up and down
	var lids := clampf(pose.face.x - 0.8 * pose.gaze.y, -0.3, 1.0)
	_eyes_mat.set_shader_parameter("blink", lids)
	_eyes_mat.set_shader_parameter("gaze", pose.gaze)
	_set_blend("blink", lids)
	_set_blend("shout", pose.face.z)
	_set_blend("frown", pose.face.y)
	_set_blend("grimace", pose.grit * (1.0 - pose.face.z))
	if _headliner_mat:
		_headliner_mat.set_shader_parameter("swing", pose.swing)
	if _crest_mat:
		_crest_mat.set_shader_parameter("swing", pose.swing)
	_hair_mat.set_shader_parameter("swing", pose.swing)
	_hair_mat.set_shader_parameter("wet", pose.effort.y * 0.6)


## Edge glow strength (0 = off), e.g. while a SPECIAL is banked.
func set_aura(amount: float) -> void:
	_paint("aura", amount)


func belt_kind() -> int:
	return _belt


## Wear a championship belt: 0 none, 1 world title (gold), 2 tag titles (silver).
func set_belt(kind: int) -> void:
	_belt = kind
	if is_node_ready():
		_fit_belt()


## How much of each build a look has. The body and most garments have a blend shape for each, and belts fit over a shirt.
static func _builds(l: WrestlerLook) -> Dictionary[String, float]:
	return {"heavy": maxf(l.mass, 0.0), "slim": maxf(-l.mass, 0.0), "muscle": l.muscle, "gut": l.gut, "fem": l.feminine,
		"shirt": 1.0 if l.shirt or l.bloodied_button_up else 0.0}


## The spine pivot is just above the navel. Keep the plates rigid as the
## champion bends and twists. Only champions need the attachment or material.
func _fit_belt() -> void:
	_set_blend("belted", (1.0 - clampf(look.gut, 0.0, 1.0)) if _belt > 0 and look else 0.0)
	if not _belt_mount:
		if _belt == 0:
			return
		_belt_mount = BoneAttachment3D.new()
		_belt_mount.bone_name = "spine"
		skeleton.add_child(_belt_mount)
		var titles := BELTS.instantiate()
		_belt_mount.add_child(titles)
		_world_title = titles.find_child("world_title", true, false)
		_tag_title = titles.find_child("tag_title", true, false)
		var material := ShaderMaterial.new()
		material.shader = BELT_SHADER
		for title in [_world_title, _tag_title]:
			title.material_override = material
			title.extra_cull_margin = 0.22
	_world_title.visible = _belt == 1
	_tag_title.visible = _belt == 2
	if _belt != 0:
		var mat := _world_title.material_override as ShaderMaterial
		mat.set_shader_parameter("tag", _belt == 2)
		if _waists.is_empty():
			_waists = JSON.parse_string(FileAccess.get_file_as_string(WAISTS_PATH))
		var builds := _builds(look)
		for part: String in ["reach", "lean"]:
			var waves := PackedFloat32Array()
			waves.resize(12)
			for build: String in builds:
				for i in waves.size():
					waves[i] += builds[build] * float(_waists[build][part][i])
			mat.set_shader_parameter(part, waves)


func apply_look() -> void:
	var l := look
	_cut_hair(l)
	_model.scale = Vector3.ONE * l.height
	_set_absolute_root_height(l.height)
	var builds := _builds(l)
	for build: String in builds:
		_set_blend(build, builds[build])
	_set_blend("abdominal_definition", l.muscle * (1.0 - smoothstep(0.15, 0.85, l.gut)))
	_fit_belt()
	for shape in WrestlerLook.FACE_SHAPES:
		_set_blend(shape, float(l.get(shape)))
	_update_crest(l)
	_update_overclock(l)
	_update_headliners(l)
	_paint("skin_color", l.skin_color)
	_paint("trunks_color", l.trunks_color)
	_paint("trim_color", l.trim_color)
	_paint("boots_color", l.boots_color)
	_paint("pads_color", l.pads_color)
	_paint("tights_color", l.tights_color)
	_paint("brow_color", l.brow_color)
	_paint("tights", 1.0 if l.tights else 0.0)
	_paint("muscle", l.muscle)
	_paint("gut", l.gut)
	_paint("kneepads", 1.0 if l.kneepads else 0.0)
	_paint("wristbands", 1.0 if l.wristbands else 0.0)
	_paint("elbowpads", 1.0 if l.elbowpads else 0.0)
	_paint("waist", l.waist)
	_paint("trunks_bottom", l.trunks_bottom)
	_paint("boot_top", l.boot_top)
	_paint("shirt", 1.0 if l.shirt else 0.0)
	_paint("button_up", l.bloodied_button_up)
	_paint("shirt_color", l.shirt_color)
	_paint("stripe_color", l.stripe_color)
	_paint("stripes", float(l.stripes))
	_paint("feminine", l.feminine)
	_paint("body_normal", NORMALS_F if l.feminine > 0.5 else NORMALS_M)
	_paint("body_definition", DEFINITION_F if l.feminine > 0.5 else DEFINITION_M)
	_paint("boots", 1.0 if l.boots else 0.0)
	_paint("singlet", 1.0 if l.singlet else 0.0)
	# a feminine body always has its chest covered: a top, unless a singlet does it
	_paint("top", 1.0 if l.top or (l.feminine > 0.5 and not l.singlet) else 0.0)
	_paint("top_color", l.top_color)
	_paint("pattern_style", _choice(l, "pattern"))
	_paint("pattern_color", l.pattern_color)
	_paint("paint_style", _choice(l, "face_paint"))
	_paint("paint_color", l.paint_color)
	_paint("paint_color2", l.paint_color2)
	_paint("mask_style", _choice(l, "mask"))
	_paint("mask_color", l.mask_color)
	_paint("mask_trim", l.mask_trim)
	_paint("tattoo_style", _choice(l, "tattoo"))
	_paint("tattoo_color", l.tattoo_color)
	_fit_garments(l)
	_lash_mat.set_shader_parameter("lash_color", l.brow_color.darkened(0.55))
	_lash_mat.set_shader_parameter("feminine", l.feminine)
	_eyes_mat.set_shader_parameter("iris_color", l.eye_color)
	var iris := clampf(l.iris_size, 0.24, 0.54)
	_eyes_mat.set_shader_parameter("iris_size", iris)
	_eyes_mat.set_shader_parameter("pupil_size", iris * (0.14 / 0.34))


## Hair and beard for a look. The scalp and jaw are shaded to match under them.
func _cut_hair(l: WrestlerLook) -> void:
	# a full mask covers the face, beard and all
	var face_hidden := l.mask not in ["none", "half", "patchwork"]
	var bald := l.hair_style in ["bald", "headguard"] or l.mask in FULL_COVERS
	_wear(_hair, "" if bald else l.hair_style)
	_wear(_beard, "" if face_hidden or l.facial_hair == "none" else "facial_" + l.facial_hair)
	# cropped hair is as dark as the roots of what grows over it, and shorn sides are darker than bright dyes
	var darker := 0.40
	if l.hair_style == "buzz":
		darker = 0.25
	elif l.hair_style in UNDERCUTS:
		darker = clampf(1.3 * l.hair_color.get_luminance() + 0.25, 0.25, 0.78)
	var under := l.hair_color.lerp(Color.BLACK, darker)
	_hair_mat.set_shader_parameter("hair_color", l.hair_color)
	_hair_mat.set_shader_parameter("streak_color", STREAKS.get(l.hair_style, l.trim_color))
	_hair_mat.set_shader_parameter("band_color", l.trim_color.lerp(Color.BLACK, 0.3))
	_beard_mat.set_shader_parameter("hair_color", l.facial_hair_dye())
	_paint("scalp", 0.0 if l.hair_style in ["bald", "headguard"] else (0.98 if l.hair_style in UNDERCUTS else 0.95))
	_paint("scalp_color", under)
	_paint("stubble", 0.16 if l.facial_hair == "none" else (0.85 if l.facial_hair == "beard" else 0.30))
	_paint("stubble_color", l.facial_hair_dye().lerp(Color.BLACK, 0.35))


## Put one of the meshes in hair.glb on a part, or nothing.
func _wear(part: MeshInstance3D, style: String) -> void:
	part.visible = style != ""
	if style == "" or part.get_meta("style", "") == style:
		return
	part.set_meta("style", style)
	part.mesh = _scene_mesh(HAIR_SCENE, style)
	for shape in _shaped:
		_shaped[shape] = _shaped[shape].filter(func(e: Array) -> bool: return e[0] != part)
	_register_shapes(part)


## The mesh of a node in an imported scene, without making the scene.
static func _scene_mesh(scene: PackedScene, node: String) -> Mesh:
	var state := scene.get_state()
	for i in state.get_node_count():
		if String(state.get_node_name(i)) == node:
			for j in state.get_node_property_count(i):
				if state.get_node_property_name(i, j) == &"mesh":
					return state.get_node_property_value(i, j)
	return null


func _register_shapes(mi: MeshInstance3D) -> void:
	for i in mi.get_blend_shape_count():
		_shaped.get_or_add(String((mi.mesh as ArrayMesh).get_blend_shape_name(i)), []).append([mi, i])


## Head pieces share one attachment and are modelled in the body's rest coordinates.
func _mount_on_head(piece: Node3D) -> void:
	if not _head_mount:
		_head_mount = BoneAttachment3D.new()
		_head_mount.bone_name = "head"
		skeleton.add_child(_head_mount)
	piece.transform = skeleton.get_bone_global_rest(skeleton.find_bone("head")).affine_inverse()
	_head_mount.add_child(piece)


func _mount_head_piece(scene: PackedScene) -> Node3D:
	var piece := scene.instantiate() as Node3D
	_mount_on_head(piece)
	return piece


func _update_headliners(l: WrestlerLook) -> void:
	var visor := l.face_paint == "visor" and l.mask == "none"
	var eclipse := l.mask == "eclipse"
	var guard := l.hair_style == "headguard" and l.mask not in FULL_COVERS
	if not _headliner_mat:
		if not visor and not guard and not eclipse and not _scene_mesh(HEADLINERS, l.hair_style):
			return
		var piece := _mount_head_piece(HEADLINERS)
		_headliner_mat = ShaderMaterial.new()
		_headliner_mat.shader = HEADLINER_SHADER
		for mi: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			_headliners[String(mi.name)] = mi
			mi.material_override = _headliner_mat
	for style in _headliners:
		_headliners[style].visible = l.hair_style == style and l.mask not in FULL_COVERS
	_headliners["visor"].visible = visor
	_headliners["headguard"].visible = guard
	_headliners["eclipse"].visible = eclipse
	_headliner_mat.set_shader_parameter("band_color", l.trunks_color)
	_headliner_mat.set_shader_parameter("edging", l.mask_trim if eclipse else l.trim_color)
	_headliner_mat.set_shader_parameter("lens", l.paint_color)
	_headliner_mat.set_shader_parameter("frame", l.mask_color if eclipse else l.paint_color2)


func _update_overclock(l: WrestlerLook) -> void:
	var optic := l.face_paint == "optic" and l.mask == "none"
	if not _optic:
		if not optic:
			return
		_optic = _mount_head_piece(OVERCLOCK_SCENE).find_child("optic", true, false)
		var material := ShaderMaterial.new()
		material.shader = OPTIC_SHADER
		_optic.material_override = material
	_optic.visible = optic
	var mat := _optic.material_override as ShaderMaterial
	mat.set_shader_parameter("shell", l.paint_color)
	mat.set_shader_parameter("light_color", l.paint_color2)


func _update_crest(l: WrestlerLook) -> void:
	if l.mask != "quetzal":
		if _crest:
			_crest.hide()
		return
	if not _crest:
		_crest = _mount_head_piece(CREST_SCENE)
		_crest_mat = ShaderMaterial.new()
		_crest_mat.shader = CREST_SHADER
		for mi in _crest.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = _crest_mat
	_crest_mat.set_shader_parameter("dye", l.mask_color)
	_crest_mat.set_shader_parameter("gold", l.mask_trim)
	_crest.show()


## A parameter of the shader that skin and garments share.
func _paint(parameter: StringName, value: Variant) -> void:
	_body_mat.set_shader_parameter(parameter, value)
	_gear_mat.set_shader_parameter(parameter, value)


func _fit_garments(l: WrestlerLook) -> void:
	for height: String in BOOT_TOPS:
		var at: Vector3 = BOOT_TOPS[height]
		var weight := clampf(minf(inverse_lerp(at.x, at.y, l.boot_top), inverse_lerp(at.z, at.y, l.boot_top)), 0.0, 1.0)
		_set_blend(height, weight)
		# a shaft of another height lies round another part of the calf
		for build: String in ["heavy", "muscle"]:
			_set_blend("%s_%s" % [build, height], weight * _builds(l)[build])
	# the later designs have bands that reach further up the forearm
	var pattern := _choice(l, "pattern")
	var band := "wristbands" if pattern < 6 else ("cuffs" if pattern == 6 else "guards")
	for n: String in _garments:
		var worn := false
		match n:
			"boots":
				worn = l.boots
			"kneepads":
				worn = l.kneepads
			"elbowpads":
				worn = l.elbowpads
			"shirt":
				worn = l.shirt or l.bloodied_button_up
			_:
				worn = l.wristbands and n == band
		(_garments[n] as MeshInstance3D).visible = worn


## Index of an enum property's value (0 = the first choice, usually "none").
static func _choice(l: WrestlerLook, property: String) -> int:
	return maxi(0, l.choices(property).find(String(l.get(property))))


func play(anim_name: StringName, blend: float = 0.15, speed: float = 1.0) -> void:
	anim_player.play(anim_name, blend, speed)


func has_animation(anim_name: StringName) -> bool:
	return anim_player.has_animation(anim_name)


static func manifest() -> Dictionary:
	return WrestlerManifest.data()


## Every part that has the shape follows: the lashes with the lids, a beard with the jaw.
func _set_blend(shape: String, value: float) -> void:
	for part: Array in _shaped.get(shape, []):
		(part[0] as MeshInstance3D).set_blend_shape_value(part[1], value)


func _setup_animations() -> void:
	var anims: Dictionary = manifest().get("animations", {})
	for anim_name in anims:
		if anim_player.has_animation(anim_name):
			var a := anim_player.get_animation(anim_name)
			a.loop_mode = Animation.LOOP_LINEAR if anims[anim_name]["loop"] else Animation.LOOP_NONE
	_own_absolute_root_clips(anims)


## The whole model is scaled by the wrestler's height, root motion included. That's right for
## distances, but a clip that ends at a different height (rolling out to the floor, climbing a
## turnbuckle) travels between arena levels whose heights are the same for everybody, and the
## game places the wrestler there absolutely (Grapples.root_xform). So this model gets its own
## copies of those clips (the imported ones are shared by every wrestler) and their root height
## keys are divided by the height in _set_absolute_root_height(). Clips that lift the root but
## come back down (carries, lifts) keep scaling with the body.
func _own_absolute_root_clips(anims: Dictionary) -> void:
	var root_bone := skeleton.find_bone("root")
	var track_path := NodePath("%s:root" % _model.get_path_to(skeleton))
	var source := anim_player.get_animation_library(&"")
	var lib := AnimationLibrary.new()
	for anim_name in source.get_animation_list():
		var a := source.get_animation(anim_name)
		var info: Dictionary = anims.get(String(anim_name), {})
		if info.has("root_end") and absf(float(info["root_end"]["pos"][1])) > 0.001:
			var t := a.find_track(track_path, Animation.TYPE_POSITION_3D)
			assert(t >= 0 and not a.track_is_compressed(t), "editable root track in " + anim_name)
			var heights := PackedFloat32Array()
			for k in a.track_get_key_count(t):
				heights.append(a.track_get_key_value(t, k).y)
			a = a.duplicate()
			_absolute_root.append({"anim": a, "track": t, "heights": heights,
				"rest": skeleton.get_bone_rest(root_bone).origin.y})
		lib.add_animation(anim_name, a)
	anim_player.remove_animation_library(&"")
	anim_player.add_animation_library(&"", lib)


## Rewrites the owned clips' root heights from the source keys, so that the scaled model travels
## exactly the authored height: rest + (y - rest) / height, which scales back up to
## height * rest + (y - rest).
func _set_absolute_root_height(height: float) -> void:
	if not is_finite(height) or height <= 0.0:
		push_warning("WrestlerModel: invalid height %s; keeping the last valid root motion" % height)
		return
	if is_equal_approx(height, _absolute_root_height):
		return
	_absolute_root_height = height
	for c in _absolute_root:
		var a: Animation = c["anim"]
		var t: int = c["track"]
		var rest: float = c["rest"]
		var heights: PackedFloat32Array = c["heights"]
		for k in heights.size():
			var p: Vector3 = a.track_get_key_value(t, k)
			p.y = rest + (heights[k] - rest) / height
			a.track_set_key_value(t, k, p)


## Keep this active for the entire tape, even when a replay rewinds to
## a ringside recovery that happened before the first rope fall.
func set_apron_clearance(enabled: bool) -> void:
	if enabled and _clearance == null:
		_clearance = RagdollFall.ApronClearance.new()
		_clearance.player = anim_player
		skeleton.add_child(_clearance)
	if _clearance:
		_clearance.active = enabled


## Cache by half-metre/second push in the model's private animation library.
## Keeping old variants lets a single replay show several different falls.
func ragdoll_clip(clip: String, push: float, tabletop := 0.0) -> String:
	var bucket := clampi(roundi(push * 2.0), 0, 10)
	var height := clampf(look.height, 0.88, 1.12)
	var variant := "ragdoll_%s_%d_%d" % [clip, bucket, roundi(height * 1000)]
	if tabletop > 0.0:
		variant += "_table_%d" % roundi(tabletop * 1000)
	if not anim_player.has_animation(variant):
		var source := anim_player.get_animation(clip)
		var info: Dictionary = manifest().animations[clip]
		var drop := -float(info.root_end.pos[1])
		var impact := 0.0 if clip in RagdollFall.CLIPS else float(info.events.impact)
		var fall := RagdollFall.bake(skeleton, source, bucket * 0.5, height, drop, impact, tabletop)
		anim_player.get_animation_library(&"").add_animation(variant, fall)
	return variant
