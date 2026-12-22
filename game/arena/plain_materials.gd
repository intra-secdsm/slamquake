@tool
extends EditorScenePostImport
## Import script of all generated models with meshes. The game never draws the materials they come with: Surfaces and
## WrestlerModel put their own over them, and want only a name and a few values. But the engine makes the shaders and
## the pipelines of whatever material a mesh has as soon as it is loaded, and a thread that loads it waits for them,
## which takes a second at the first start. So a material without a shader takes the place of each, for which the
## engine makes nothing. What Surfaces wants to know is in its metadata, under the names of the shader's parameters.
##
## Godot doesn't import the models again when only this script changes: delete game/.godot/imported/*.glb-* first.


func _post_import(scene: Node) -> Object:
	var stubs := {}
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var plain := node.mesh.surface_get_material(i) as BaseMaterial3D
			if plain and not stubs.has(plain):
				stubs[plain] = _stub(plain)
			if plain:
				node.mesh.surface_set_material(i, stubs[plain])
	return scene


func _stub(plain: BaseMaterial3D) -> ShaderMaterial:
	var stub := ShaderMaterial.new()
	stub.resource_name = plain.resource_name
	stub.set_meta("albedo", plain.albedo_color)
	stub.set_meta("roughness", plain.roughness)
	stub.set_meta("metallic", plain.metallic)
	if plain.emission_enabled:
		stub.set_meta("emission", plain.emission)
		stub.set_meta("glow", plain.emission_energy_multiplier)
	return stub
