class_name ReplayStage
extends RefCounted
## Record only the visible mesh of each prop. The replay copies have no bodies,
## collisions or gameplay signals. New fragments are absent from older frames.

var _sources: Array[MeshInstance3D] = []
var _copies: Array[MeshInstance3D] = []
var _visibility: Array[bool] = []


func setup(m: Match) -> void:
	for prop in m.chairs + m.tables:
		_track(prop)
	m.child_entered_tree.connect(_track)


func _track(node: Node) -> void:
	if node is RigidBody3D or node is FoldingTable:
		for child in node.get_children():
			if child is MeshInstance3D and not _sources.has(child):
				_sources.append(child)


func capture() -> Array:
	var poses := []
	for mesh in _sources:
		poses.append(mesh.global_transform if mesh.visible else null)
	return poses


func begin(parent: Node) -> void:
	for mesh in _sources:
		_visibility.append(mesh.visible)
		mesh.hide()
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		for i in mesh.get_surface_override_material_count():
			copy.set_surface_override_material(i, mesh.get_surface_override_material(i))
		parent.add_child(copy)
		_copies.append(copy)


func show_frame(poses: Array) -> void:
	for i in _copies.size():
		var copy := _copies[i]
		copy.visible = i < poses.size() and poses[i] != null
		if copy.visible:
			copy.global_transform = poses[i]


func restore() -> void:
	for i in _copies.size():
		_sources[i].visible = _visibility[i]
	_copies.clear()
	_visibility.clear()
