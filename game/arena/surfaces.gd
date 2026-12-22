class_name Surfaces
extends RefCounted
## What the ring, the arenas and the props are made of. The Blender scripts name every material and
## give it a colour, a roughness and a glow. dress() turns each one into the stuff it stands for, with
## the tiling pictures from blender/wrestle_gen/surfaces.py laid over it in metres.

const SHADER := preload("res://arena/surface.gdshader")
const SIGNS := preload("res://assets/generated/textures/signs.png")
const APRON := preload("res://assets/generated/textures/apron_print.png")

const METAL := preload("res://assets/generated/textures/metal_detail.png")
const CONCRETE := preload("res://assets/generated/textures/concrete_detail.png")
const WEAVE := preload("res://assets/generated/textures/weave_detail.png")
const WOOD := preload("res://assets/generated/textures/wood_detail.png")
const TREAD := preload("res://assets/generated/textures/tread_detail.png")
const LEATHER := preload("res://assets/generated/textures/leather_detail.png")
const GRILLE := preload("res://assets/generated/textures/grille_detail.png")
const BRICK := preload("res://assets/generated/textures/brick_detail.png")
const SAND := preload("res://assets/generated/textures/sand_detail.png")
const SUITES := preload("res://assets/generated/textures/suites.png")
const TABLE := preload("res://assets/generated/textures/table_print.png")

## Shader parameters of each kind of stuff. `tile` is how many metres one repeat of its picture covers.
const STUFF := {
	"steel": {"detail": METAL, "tile": 0.5, "relief": 1.0, "tone": 0.45, "polish": 0.30, "variety": 0.16},
	"painted": {"detail": METAL, "tile": 0.5, "relief": 0.45, "tone": 0.14, "polish": 0.24, "variety": 0.10, "wear": 0.85},
	"tread": {"detail": TREAD, "tile": 0.16, "relief": 1.0, "tone": 0.9, "polish": 0.30, "variety": 0.10},
	"vinyl": {"detail": LEATHER, "tile": 0.34, "relief": 0.55, "tone": 0.12, "polish": 0.26, "variety": 0.20},
	"cloth": {"detail": WEAVE, "tile": 0.03, "relief": 0.9, "tone": 0.35, "variety": 0.12, "sheen": 0.9, "specular": 0.3},
	"concrete": {"detail": CONCRETE, "tile": 1.2, "relief": 1.0, "tone": 0.75, "polish": 0.45, "variety": 0.10},
	"wood": {"detail": WOOD, "tile": 1.0, "relief": 0.8, "tone": 0.55, "polish": 0.20, "variety": 0.18},
	"rubber": {"detail": LEATHER, "tile": 0.12, "relief": 0.7, "tone": 0.20, "polish": 0.12, "variety": 0.10},
	"plastic": {"detail": LEATHER, "tile": 0.05, "relief": 0.25, "tone": 0.06, "polish": 0.10, "variety": 0.08},
	"enamel": {"detail": METAL, "tile": 0.5, "relief": 0.25, "tone": 0.10, "polish": 0.16, "variety": 0.10},
	"polished": {"detail": CONCRETE, "tile": 2.4, "relief": 0.05, "tone": 0.35, "polish": 0.22, "variety": 0.05},
	"court": {"detail": WOOD, "tile": 1.0, "relief": 0.18, "tone": 0.45, "polish": 0.14, "variety": 0.05},
	"laminate": {"detail": WOOD, "tile": 1.0, "relief": 0.0, "tone": 0.0, "polish": 0.18, "variety": 0.0},
	"chipboard": {"detail": SAND, "tile": 0.09, "relief": 1.0, "tone": 0.9, "polish": 0.10, "variety": 0.25, "specular": 0.25},
	"brick": {"detail": BRICK, "tile": 1.0, "relief": 1.0, "tone": 1.1, "polish": 0.30, "variety": 0.05},
	"sand": {"detail": SAND, "tile": 2.0, "relief": 1.0, "tone": 0.7, "polish": 0.10, "variety": 0.0},
	"grille": {"detail": GRILLE, "tile": 0.06, "relief": 1.0, "tone": 1.7, "polish": 0.0, "variety": 0.10},
	"velvet": {"detail": WEAVE, "tile": 0.03, "relief": 0.6, "tone": 0.25, "variety": 0.10, "sheen": 2.2, "specular": 0.2},
	"footlit": {"detail": WEAVE, "tile": 0.03, "relief": 0.6, "tone": 0.25, "variety": 0.10, "sheen": 1.6, "specular": 0.2, "uplight": 6.0},
	"paper": {"variety": 0.10, "specular": 0.3},
	"leaf": {"variety": 0.55, "specular": 0.35, "sheen": 0.5},
	"light": {},
	"pane": {"detail": CONCRETE, "tile": 3.1, "relief": 0.0, "tone": 0.3, "polish": 0.1, "uneven": 1.0},
}
const MADE_OF := {
	"apron": "cloth", "piping": "vinyl", "post": "steel", "steel_dark": "steel", "chrome": "steel", "pad": "vinyl", "pad_print": "vinyl",
	"pad_seam": "vinyl", "lace": "cloth", "steps": "steel", "steps_tread": "tread", "steps_side": "painted", "steps_print": "painted",
	"rubber": "rubber", "floor_mat": "vinyl", "floor_seam": "rubber", "barricade": "vinyl", "barricade_print": "vinyl",
	"barricade_pad": "vinyl", "barricade_frame": "painted", "arena_floor": "concrete",
	# the stands and the hall
	"seat_tier": "concrete", "seat_riser": "concrete", "tier_edge": "steel", "tier_side": "enamel", "step_edge": "painted", "rail": "steel",
	"wall": "concrete", "ceiling": "concrete", "doorway": "light", "window": "light", "drape": "footlit", "girder": "painted",
	"banner": "cloth", "exit_sign": "light",
	# the set
	"stage": "enamel", "stage_floor": "polished", "trim": "steel", "truss": "steel", "logo": "steel", "logo_side": "light", "logo_rim": "light",
	"neon_pink": "light", "neon_cyan": "light", "led_pink": "light", "led_cyan": "light", "led_gold": "light", "screen": "light",
	"fixture": "plastic", "lens": "light", "ramp": "tread", "runner": "cloth", "curtain": "velvet", "speaker": "plastic", "speaker_grille": "grille",
	# ringside
	"floor_gloss": "polished", "desk": "enamel", "desk_top": "enamel", "desk_print": "vinyl", "case": "vinyl", "case_print": "vinyl",
	"paper": "paper", "brass": "steel", "table_wood": "wood", "folding_chair": "steel",
	# the gym
	"gym_block": "concrete", "gym_wood": "wood", "court": "court", "court_line": "enamel", "varsity": "enamel", "paint": "enamel",
	"backboard": "enamel", "net": "cloth", "valance": "velvet", "roof_deck": "painted", "joist": "painted", "duct": "steel",
	"glass_block": "light", "sign_lit": "light", "sign": "enamel",
	# the foundry
	"brick": "brick", "concrete": "concrete", "oxide": "painted", "pipe_green": "painted", "pane": "pane", "furnace": "light",
	"hazard": "painted", "hazard_black": "painted", "drum": "painted", "floor_wet": "concrete", "fan_blade": "steel",
	# the beach
	"sand": "sand", "boardwalk": "wood", "beach_wood": "wood", "beach_blue": "wood", "bark": "wood", "leaf": "leaf", "leaf_tip": "leaf",
	"bamboo": "wood", "bulb": "light", "canopy": "cloth", "canopy_pale": "cloth",
	# the gala
	"gilt": "steel", "velvet": "footlit", "carpet": "velvet", "crystal": "light",
	# the chair and the table
	"chair_metal": "steel", "chair_seat": "painted", "chair_print": "painted", "chair_rubber": "rubber",
	"table_top": "laminate", "table_edge": "plastic", "table_under": "wood", "table_break": "chipboard", "table_legs": "painted",
}
const PRINTED := {"apron": APRON, "pad_print": SIGNS, "steps_print": SIGNS, "barricade_print": SIGNS, "banner": SIGNS, "exit_sign": SIGNS,
	"desk_print": SIGNS, "case_print": SIGNS, "sign": SIGNS, "sign_lit": SIGNS, "window": SUITES,
	"chair_print": SIGNS, "table_top": TABLE}
## How brightly the pictures with a lamp behind them shine.
const LIT := {"exit_sign": 2.2, "sign_lit": 1.3, "sign": 0.12, "banner": 0.10, "window": 1.5}
## Materials that move, each with a shader of its own. Arena keeps their clocks.
const LIVE := {
	"led_board": preload("res://arena/led_board.gdshader"), "led_meter": preload("res://arena/led_meter.gdshader"),
	"water": preload("res://arena/water.gdshader"), "flame": preload("res://arena/flame.gdshader"),
}
const BOARDS := preload("res://assets/generated/textures/boards.png")


## Give every mesh under `root` its real materials, and return them by name. Pieces of the same material share one.
static func dress(root: Node) -> Dictionary:
	var made := {}
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var plain := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if plain == null or not (MADE_OF.has(plain.resource_name) or LIVE.has(plain.resource_name)):
				continue
			if not made.has(plain.resource_name):
				made[plain.resource_name] = material(plain)
			mesh.set_surface_override_material(i, made[plain.resource_name])
	# Meshes let go of their materials before the renderer forgets the meshes, and it complains if one that has yet to be
	# drawn is thrown away. `root` outlives the meshes in it.
	root.set_meta("dressed", made)
	return made


static func material(plain: StandardMaterial3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.resource_name = plain.resource_name
	mat.shader = LIVE.get(plain.resource_name, SHADER)
	mat.set_shader_parameter("albedo", plain.albedo_color)
	mat.set_shader_parameter("roughness", plain.roughness)
	mat.set_shader_parameter("metallic", plain.metallic)
	if plain.emission_enabled:
		mat.set_shader_parameter("emission", plain.emission)
		mat.set_shader_parameter("glow", plain.emission_energy_multiplier)
	if LIVE.has(plain.resource_name):
		if plain.resource_name == "led_board":
			mat.set_shader_parameter("letters", BOARDS)
		return mat
	var stuff: Dictionary = STUFF[MADE_OF[plain.resource_name]]
	for key: String in stuff:
		if key == "tile":
			mat.set_shader_parameter("repeats", Vector2.ONE / float(stuff.tile))
		else:
			mat.set_shader_parameter(key, stuff[key])
	if PRINTED.has(plain.resource_name):
		mat.set_shader_parameter("printed", true)
		mat.set_shader_parameter("picture", PRINTED[plain.resource_name])
		mat.set_shader_parameter("lit", LIT.get(plain.resource_name, 0.0))
	return mat
