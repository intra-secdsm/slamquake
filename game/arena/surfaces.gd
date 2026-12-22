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
}
const MADE_OF := {
	"apron": "cloth", "piping": "vinyl", "post": "steel", "steel_dark": "steel", "chrome": "steel", "pad": "vinyl", "pad_print": "vinyl",
	"pad_seam": "vinyl", "lace": "cloth", "steps": "steel", "steps_tread": "tread", "steps_side": "painted", "steps_print": "painted",
	"rubber": "rubber", "floor_mat": "vinyl", "floor_seam": "rubber", "barricade": "vinyl", "barricade_print": "vinyl",
	"barricade_pad": "vinyl", "barricade_frame": "painted", "arena_floor": "concrete",
}
const PRINTED := {"apron": APRON, "pad_print": SIGNS, "steps_print": SIGNS, "barricade_print": SIGNS}


## Give every mesh under `root` its real materials. Pieces of the same material share one.
static func dress(root: Node) -> void:
	var made := {}
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var plain := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if plain == null or not MADE_OF.has(plain.resource_name):
				continue
			if not made.has(plain.resource_name):
				made[plain.resource_name] = material(plain)
			mesh.set_surface_override_material(i, made[plain.resource_name])


static func material(plain: StandardMaterial3D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.resource_name = plain.resource_name
	mat.shader = SHADER
	mat.set_shader_parameter("albedo", plain.albedo_color)
	mat.set_shader_parameter("roughness", plain.roughness)
	mat.set_shader_parameter("metallic", plain.metallic)
	if plain.emission_enabled:
		mat.set_shader_parameter("emission", plain.emission)
		mat.set_shader_parameter("glow", plain.emission_energy_multiplier)
	var stuff: Dictionary = STUFF[MADE_OF[plain.resource_name]]
	for key: String in stuff:
		if key == "tile":
			mat.set_shader_parameter("repeats", Vector2.ONE / float(stuff.tile))
		else:
			mat.set_shader_parameter(key, stuff[key])
	if PRINTED.has(plain.resource_name):
		mat.set_shader_parameter("printed", true)
		mat.set_shader_parameter("picture", PRINTED[plain.resource_name])
	return mat
