class_name Props
## Access to meshes in the generated props.glb (chair, table, table pieces).

const SCENE := preload("res://assets/generated/props.glb")

## node name -> [Mesh, Transform3D], read once from the scene. Only the resources are kept:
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
	return mi


static func _read_parts() -> void:
	var scene := SCENE.instantiate()
	for src: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		if not _parts.has(String(src.name)):      # as find_child would: the first of a name
			_parts[String(src.name)] = [src.mesh, src.transform]
	scene.free()
