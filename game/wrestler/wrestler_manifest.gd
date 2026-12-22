class_name WrestlerManifest
## What Blender wrote down about the generated wrestler: how long every animation is, when its
## events come, where it leaves the root bone, and which blend shapes the body has.
## Kept apart from WrestlerModel, which preloads the models and the textures: the move lists, and
## with them the autoloads, need only this, and the loading screen can't move before those are in.

const PATH := "res://assets/generated/wrestler.json"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data
