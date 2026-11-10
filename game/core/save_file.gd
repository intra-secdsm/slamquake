class_name SaveFile
## Writing the player's save files (career, created wrestlers, unlocks) without ever
## leaving one half-written.


## Replace the file at `path` with `text`. The text goes to a temporary file beside it, which
## takes the real file's place only once it is complete, so a write that fails (a full disk,
## a folder that can't be written) leaves the file that was there untouched. False if it
## failed; `who` names the caller in the warning.
static func write(path: String, text: String, who: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("%s: can't write %s (%s)" % [who, path, error_string(FileAccess.get_open_error())])
		return false
	var stored := f.store_string(text) and f.get_error() == OK
	f.close()
	var from := ProjectSettings.globalize_path(tmp)
	var to := ProjectSettings.globalize_path(path)
	if not stored:
		push_warning("%s: can't write %s (the write was cut short)" % [who, path])
		DirAccess.remove_absolute(from)
		return false
	if DirAccess.rename_absolute(from, to) != OK:
		# where a rename can't replace an existing file: move the old one out of the way.
		# recover() finishes the job if this is interrupted between the two steps.
		DirAccess.remove_absolute(to)
		if DirAccess.rename_absolute(from, to) != OK:
			push_warning("%s: can't write %s (couldn't put the new file in place)" % [who, path])
			return false
	return true


## Before reading `path`: if a replacement was interrupted after the old file was moved away
## but before the new one took its place, put the new one in place.
static func recover(path: String) -> void:
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".tmp"):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))


## Delete the file (and anything left of an interrupted write).
static func erase(path: String) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".tmp"))
