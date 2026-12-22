class_name Props
## Access to meshes in the generated props.glb (chair, table, table pieces).

const SCENE := preload("res://assets/generated/props.glb")

## node name -> [Mesh, Transform3D, materials], read once from the scene. Only the resources are kept:
## the scene they came from is freed straight away, so nothing outlives the game.
static var _parts := {}


static func mesh_node(node_name: String) -> MeshInstance3D:
	if _parts.is_empty():
		_read_parts()
	var mi := MeshInstance3D.new()
	if not _parts.has(node_name):
		push_error("Props: no mesh called %s in props.glb" % node_name)
		return mi
	mi.mesh = _parts[node_name][0]
	mi.transform = _parts[node_name][1]
	for i: int in _parts[node_name][2].size():
		mi.set_surface_override_material(i, _parts[node_name][2][i])
	return mi


static func _read_parts() -> void:
	var scene := SCENE.instantiate()
	Surfaces.dress(scene)
	for src: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if not _parts.has(String(src.name)):      # as find_child would: the first of a name
			var materials := range(src.mesh.get_surface_count()).map(src.get_surface_override_material)
			_parts[String(src.name)] = [src.mesh, src.transform, materials]
	scene.free()
