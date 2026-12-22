class_name ShaderList
extends Resource
## Every shader the game draws with, for the exporter: shader_list.tres holds one material for each.
##
## An export compiles ("bakes") the shaders of the materials it finds in saved scenes and resources. This game makes its
## materials in code, so without the list nearly all of its shaders would be compiled on the player's machine, at the
## first start and in the middle of the first match. Nothing reads the list while the game runs.
##
## A new .gdshader needs a ShaderMaterial in the list. A built-in material made in code (StandardMaterial3D,
## ParticleProcessMaterial) needs one like it only if it is of a new kind: Godot writes the shader of those from the
## switches that are set and from which curves and ramps are there, and colours, sizes and textures don't matter.
## tests/unit/test_shader_list.gd fails when something is missing.

@export var materials: Array[Material] = []
