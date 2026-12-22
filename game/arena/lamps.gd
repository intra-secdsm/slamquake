class_name Lamps
extends Node3D
## The glare and the beams of every lamp that the arena generator built (arena.json), drawn in two calls.
## These only look like light: ArenaLighting and Arena own the real ones. `level` is how bright they are and
## `clock` moves the swinging ones.

const LIST := "res://assets/generated/arena.json"
const WARM := Color(1.0, 0.86, 0.68)
const FIRE := Color(1.0, 0.42, 0.10)

var venue: String
var flares: MultiMeshInstance3D
var beams: MultiMeshInstance3D
var _materials: Array[ShaderMaterial] = []     # they must outlive the nodes, as in Surfaces.dress()

var level := 1.0:
	set(v):
		level = v
		_set_all("level", v)
var clock := 0.0:
	set(v):
		clock = v
		_set_all("clock", v)


func _init(id := "tv") -> void:
	venue = id


func _ready() -> void:
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(LIST))[venue]
	var glare := QuadMesh.new()
	glare.size = Vector2(2, 2)
	flares = _draw("Flares", list, glare, preload("res://arena/lamp_flare.gdshader"))
	var strip := QuadMesh.new()
	strip.size = Vector2(2, 1)
	strip.center_offset = Vector3(0, 0.5, 0)
	strip.subdivide_depth = 11
	beams = _draw("Beams", list.filter(func(lamp: Array) -> bool: return lamp[8] > 0.0), strip, preload("res://arena/lamp_beam.gdshader"))
	level = level


## Each lamp is [place, direction, colour, size, length and width of its beam, swing, power].
func _draw(title: String, list: Array, mesh: Mesh, shader: Shader) -> MultiMeshInstance3D:
	var colours: Array = [Venues.COLORS[venue][0], Venues.COLORS[venue][1], WARM, FIRE]
	var buffer := PackedFloat32Array()
	for lamp: Array in list:
		var way := Vector3(lamp[3], lamp[4], lamp[5]).normalized()
		var b := Basis.looking_at(-way, Vector3.RIGHT if absf(way.y) > 0.98 else Vector3.UP)
		var tint: Color = (colours[int(lamp[6])] as Color).srgb_to_linear()
		buffer.append_array(PackedFloat32Array([
			b.x.x, b.y.x, b.z.x, lamp[0],
			b.x.y, b.y.y, b.z.y, lamp[1],
			b.x.z, b.y.z, b.z.z, lamp[2],
			tint.r, tint.g, tint.b, lamp[11],
			lamp[7], lamp[8], lamp[9], lamp[10]]))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	if not list.is_empty():
		mm.buffer = buffer
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_materials.append(mat)
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the shaders place the corners themselves
	node.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 45, 80))
	add_child(node)
	return node


func _set_all(parameter: String, value: float) -> void:
	for mat in _materials:
		mat.set_shader_parameter(parameter, value)
