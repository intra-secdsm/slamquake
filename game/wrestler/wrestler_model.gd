class_name WrestlerModel
extends Node3D
## Visual wrestler: the generated rig/body with a WrestlerLook applied and an
## AnimationPlayer whose loop flags come from the generated manifest.

const MODEL_SCENE := preload("res://assets/generated/wrestler.glb")
const MANIFEST_PATH := "res://assets/generated/wrestler.json"
const BODY_SHADER := preload("res://fx/wrestler_body.gdshader")
const HAIR_SHADER := preload("res://fx/wrestler_hair.gdshader")
const EYES_SHADER := preload("res://fx/wrestler_eyes.gdshader")
const CREST_SCENE := preload("res://assets/generated/quetzal_crest.glb")
const CREST_SHADER := preload("res://fx/quetzal_crest.gdshader")
const OVERCLOCK_SCENE := preload("res://assets/generated/overclock.glb")
const OPTIC_SHADER := preload("res://fx/overclock_optic.gdshader")
const SURGE_SHADER := preload("res://fx/overclock_hair.gdshader")

const BELTS := preload("res://assets/generated/belts.glb")
const BELT_SHADER := preload("res://fx/title_belt.gdshader")
const HEADLINERS := preload("res://assets/generated/headliners.glb")
const HEADLINER_SHADER := preload("res://fx/headliners.gdshader")
const LOCKS := ["tempest", "dynamo", "flare", "gambit", "breaker", "riot", "stringy", "raven", "rosette", "hotrod", "crucible", "glacier"]
const FULL_COVERS := ["quetzal", "eclipse"]

static var _manifest: Dictionary = {}

@export var look: WrestlerLook:
	set(value):
		look = value
		if is_node_ready():
			apply_look()

var skeleton: Skeleton3D
var anim_player: AnimationPlayer
var pair_pose: PairPose
var acting: WrestlerActing
var contact_fall: ContactFall
var body: MeshInstance3D
var _hair: Dictionary = {}   # style -> MeshInstance3D
var _facial: Dictionary = {}   # facial hair style -> MeshInstance3D
var _body_mat := ShaderMaterial.new()
var _belt := 0                 # championship belt worn (see set_belt)
var _belt_mount: BoneAttachment3D
var _world_title: MeshInstance3D
var _tag_title: MeshInstance3D
var _hair_mat := ShaderMaterial.new()
var _beard_mat := ShaderMaterial.new()
var _eyes_mat := ShaderMaterial.new()
var _head_mount: BoneAttachment3D
var _crest: Node3D
var _optic: MeshInstance3D
var _surge: MeshInstance3D
var _headliners: Dictionary[String, MeshInstance3D] = {}
var _headliner_mat: ShaderMaterial
var _crest_mat: ShaderMaterial
var _model: Node3D
# Clips that end at another arena level (floor, apron, turnbuckle): this model's own copy of each,
# with the root track's index and the untouched source key heights. See _set_absolute_root_height().
var _absolute_root: Array[Dictionary] = []
var _absolute_root_height := 1.0
var _clearance: RagdollFall.ApronClearance


func _ready() -> void:
	_model = MODEL_SCENE.instantiate()
	add_child(_model)
	skeleton = _model.find_child("Skeleton3D", true, false)
	anim_player = _model.find_child("AnimationPlayer", true, false)
	pair_pose = PairPose.new()
	pair_pose.player = anim_player
	skeleton.add_child(pair_pose)
	acting = WrestlerActing.new()
	skeleton.add_child(acting)
	_body_mat.shader = BODY_SHADER
	_hair_mat.shader = HAIR_SHADER
	_beard_mat.shader = HAIR_SHADER
	_eyes_mat.shader = EYES_SHADER
	for mi in skeleton.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		if n == "body":
			body = mi
			mi.material_override = _body_mat
		elif n == "eyes":
			mi.material_override = _eyes_mat
		elif n.begins_with("hair_"):
			_hair[n.trim_prefix("hair_")] = mi
			mi.material_override = _hair_mat
		elif n.begins_with("facial_"):
			_facial[n.trim_prefix("facial_")] = mi
			mi.material_override = _beard_mat
	_setup_animations()
	if look == null:
		look = WrestlerLook.new()
	apply_look()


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
	_body_mat.set_shader_parameter("effort", pose.effort)
	_eyes_mat.set_shader_parameter("blink", pose.face.x)
	_set_blend("shout", pose.face.z)
	if look.facial_hair in _facial:
		var beard: MeshInstance3D = _facial[look.facial_hair]
		beard.set_blend_shape_value(beard.find_blend_shape_by_name("shout"), pose.face.z)
	if _headliner_mat:
		_headliner_mat.set_shader_parameter("swing", pose.swing)
	if _crest_mat:
		_crest_mat.set_shader_parameter("swing", pose.swing)
	if _surge:
		(_surge.material_override as ShaderMaterial).set_shader_parameter("swing", pose.swing)
	if look.hair_style in ["mullet", "long", "ponytail"]:
		_hair_mat.set_shader_parameter("swing", pose.strands)


## Edge glow strength (0 = off), e.g. while a SPECIAL is banked.
func set_aura(amount: float) -> void:
	_body_mat.set_shader_parameter("aura", amount)


func belt_kind() -> int:
	return _belt


## Wear a championship belt: 0 none, 1 world title (gold), 2 tag titles (silver).
func set_belt(kind: int) -> void:
	_belt = kind
	if is_node_ready():
		_fit_belt()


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
		mat.set_shader_parameter("build", Vector3(look.mass, look.gut, look.feminine))


func apply_look() -> void:
	var l := look
	_model.scale = Vector3.ONE * l.height
	_set_absolute_root_height(l.height)
	_set_blend("heavy", maxf(l.mass, 0.0))
	_set_blend("slim", maxf(-l.mass, 0.0))
	_set_blend("muscle", l.muscle)
	_set_blend("abdominal_definition", l.muscle * (1.0 - smoothstep(0.15, 0.85, l.gut)))
	_set_blend("gut", l.gut)
	_fit_belt()
	_set_blend("kneepads", 1.0 if l.kneepads else 0.0)
	_set_blend("fem", l.feminine)
	_set_blend("barefoot", 0.0 if l.boots else 1.0)
	# the face, and the facial hair that has to stay on it
	for shape in WrestlerLook.FACE_SHAPES:
		var amount := float(l.get(shape))
		_set_blend(shape, amount)
		for style in _facial:
			var mi: MeshInstance3D = _facial[style]
			var idx := mi.find_blend_shape_by_name(shape)
			if idx >= 0:
				mi.set_blend_shape_value(idx, amount)
	_update_crest(l)
	_update_overclock(l)
	_update_headliners(l)
	var undercut := l.hair_style == "surge" or l.hair_style in LOCKS
	var base_hair := "buzz" if undercut else l.hair_style
	for style in _hair:
		_hair[style].visible = style == base_hair and l.mask not in FULL_COVERS
	# a full mask covers the face, beard and all
	var face_hidden := l.mask not in ["none", "half", "patchwork"]
	for style in _facial:
		_facial[style].visible = style == l.facial_hair and not face_hidden
	_beard_mat.set_shader_parameter("hair_color", l.facial_hair_dye())

	var m := _body_mat
	m.set_shader_parameter("skin_color", l.skin_color)
	m.set_shader_parameter("trunks_color", l.trunks_color)
	m.set_shader_parameter("trim_color", l.trim_color)
	m.set_shader_parameter("boots_color", l.boots_color)
	m.set_shader_parameter("pads_color", l.pads_color)
	m.set_shader_parameter("tights_color", l.tights_color)
	m.set_shader_parameter("brow_color", l.brow_color)
	m.set_shader_parameter("tights", 1.0 if l.tights else 0.0)
	m.set_shader_parameter("kneepads", 1.0 if l.kneepads else 0.0)
	m.set_shader_parameter("wristbands", 1.0 if l.wristbands else 0.0)
	m.set_shader_parameter("elbowpads", 1.0 if l.elbowpads else 0.0)
	m.set_shader_parameter("waist", l.waist)
	m.set_shader_parameter("trunks_bottom", l.trunks_bottom)
	m.set_shader_parameter("boot_top", l.boot_top)
	m.set_shader_parameter("shirt", 1.0 if l.shirt else 0.0)
	m.set_shader_parameter("button_up", l.bloodied_button_up)
	m.set_shader_parameter("shirt_color", l.shirt_color)
	m.set_shader_parameter("stripe_color", l.stripe_color)
	m.set_shader_parameter("stripes", float(l.stripes))
	m.set_shader_parameter("feminine", l.feminine)
	m.set_shader_parameter("boots", 1.0 if l.boots else 0.0)
	m.set_shader_parameter("singlet", 1.0 if l.singlet else 0.0)
	# a feminine body always has its chest covered: a top, unless a singlet does it
	m.set_shader_parameter("top", 1.0 if l.top or (l.feminine > 0.5 and not l.singlet) else 0.0)
	m.set_shader_parameter("top_color", l.top_color)
	m.set_shader_parameter("pattern_style", _choice(l, "pattern"))
	m.set_shader_parameter("pattern_color", l.pattern_color)
	m.set_shader_parameter("paint_style", _choice(l, "face_paint"))
	m.set_shader_parameter("paint_color", l.paint_color)
	m.set_shader_parameter("paint_color2", l.paint_color2)
	m.set_shader_parameter("mask_style", _choice(l, "mask"))
	m.set_shader_parameter("mask_color", l.mask_color)
	m.set_shader_parameter("mask_trim", l.mask_trim)
	m.set_shader_parameter("tattoo_style", _choice(l, "tattoo"))
	m.set_shader_parameter("tattoo_color", l.tattoo_color)
	# The buzz mesh forms a dark undercut underneath the swept locks.
	var dye := l.hair_color.darkened(0.75) if undercut else l.hair_color
	_hair_mat.set_shader_parameter("hair_color", dye)
	_hair_mat.set_shader_parameter("swing", Vector3.ZERO)
	_eyes_mat.set_shader_parameter("lid_color", l.skin_color)
	_eyes_mat.set_shader_parameter("iris_color", l.eye_color)
	var iris := clampf(l.iris_size, 0.24, 0.54)
	_eyes_mat.set_shader_parameter("iris_size", iris)
	_eyes_mat.set_shader_parameter("pupil_size", iris * (0.14 / 0.34))


## Head pieces share one attachment and are modelled in the body's rest coordinates.
func _mount_head_piece(scene: PackedScene) -> Node3D:
	if not _head_mount:
		_head_mount = BoneAttachment3D.new()
		_head_mount.bone_name = "head"
		skeleton.add_child(_head_mount)
	var piece := scene.instantiate() as Node3D
	piece.transform = skeleton.get_bone_global_rest(skeleton.find_bone("head")).affine_inverse()
	_head_mount.add_child(piece)
	return piece


func _update_headliners(l: WrestlerLook) -> void:
	var visor := l.face_paint == "visor" and l.mask == "none"
	var eclipse := l.mask == "eclipse"
	var guard := l.hair_style == "headguard" and l.mask not in FULL_COVERS
	if not _headliner_mat:
		if not visor and not guard and not eclipse and l.hair_style not in LOCKS:
			return
		var piece := _mount_head_piece(HEADLINERS)
		_headliner_mat = ShaderMaterial.new()
		_headliner_mat.shader = HEADLINER_SHADER
		for mi: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			_headliners[String(mi.name)] = mi
			mi.material_override = _headliner_mat
	for style in LOCKS:
		_headliners[style].visible = l.hair_style == style and l.mask not in FULL_COVERS
	_headliners["visor"].visible = visor
	_headliners["headguard"].visible = guard
	_headliners["eclipse"].visible = eclipse
	_headliner_mat.set_shader_parameter("dye", l.hair_color)
	_headliner_mat.set_shader_parameter("band_color", l.trunks_color)
	_headliner_mat.set_shader_parameter("edging", l.mask_trim if eclipse else l.trim_color)
	_headliner_mat.set_shader_parameter("lens", l.paint_color)
	_headliner_mat.set_shader_parameter("frame", l.mask_color if eclipse else l.paint_color2)


func _update_overclock(l: WrestlerLook) -> void:
	var optic := l.face_paint == "optic" and l.mask == "none"
	var surge := l.hair_style == "surge" and l.mask not in FULL_COVERS
	if not _optic:
		if not optic and not surge:
			return
		var piece := _mount_head_piece(OVERCLOCK_SCENE)
		_optic = piece.find_child("optic", true, false)
		_surge = piece.find_child("surge", true, false)
		_optic.material_override = ShaderMaterial.new()
		_surge.material_override = ShaderMaterial.new()
		(_optic.material_override as ShaderMaterial).shader = OPTIC_SHADER
		(_surge.material_override as ShaderMaterial).shader = SURGE_SHADER
	_optic.visible = optic
	_surge.visible = surge
	var mat := _optic.material_override as ShaderMaterial
	mat.set_shader_parameter("shell", l.paint_color)
	mat.set_shader_parameter("light_color", l.paint_color2)
	(_surge.material_override as ShaderMaterial).set_shader_parameter("dye", l.hair_color)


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


## Index of an enum property's value (0 = the first choice, usually "none").
static func _choice(l: WrestlerLook, property: String) -> int:
	return maxi(0, l.choices(property).find(String(l.get(property))))


func play(anim_name: StringName, blend: float = 0.15, speed: float = 1.0) -> void:
	anim_player.play(anim_name, blend, speed)


func has_animation(anim_name: StringName) -> bool:
	return anim_player.has_animation(anim_name)


static func manifest() -> Dictionary:
	if _manifest.is_empty():
		_manifest = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	return _manifest


func _set_blend(shape: String, value: float) -> void:
	var idx := body.find_blend_shape_by_name(shape)
	if idx >= 0:
		body.set_blend_shape_value(idx, value)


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
