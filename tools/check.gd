# SPDX-License-Identifier: MPL-2.0
# Loads every project-owned script, resource and scene so that the engine
# reports parse errors and promoted warnings. Run through `just check`.
extends SceneTree

const ROOTS: Array[String] = [
	"res://addons/dealtales", "res://examples", "res://tests", "res://tools"
]
## Loaded before the rest. The two-player scripts refer to each other, and
## when a file of one game is the first of them to be loaded, Godot 4.7.2
## leaves script objects unfreed at exit. With the session, which refers to
## all of them, loaded first it does not. Every file is still loaded and any
## other leak still fails.
const FIRST: String = "res://addons/dealtales/duel/duel_session.gd"
const EXTENSIONS: Array[String] = ["gd", "tres", "tscn", "res", "scn", "dialogue"]


func _initialize() -> void:
	ResourceLoader.load(FIRST)
	var failures: Array[String] = []
	var loaded: int = 0
	for root_path: String in ROOTS:
		for path: String in _collect(root_path):
			var resource: Resource = ResourceLoader.load(path)
			if resource == null:
				failures.append(path)
				continue
			var script: GDScript = resource as GDScript
			if script != null and not script.can_instantiate() and not _is_abstract(script):
				failures.append(path)
				continue
			loaded += 1
	for path: String in failures:
		printerr("CHECK FAILED: %s" % path)
	print("check: loaded %d project files, %d failed" % [loaded, failures.size()])
	quit(1 if not failures.is_empty() or loaded == 0 else 0)


func _is_abstract(script: GDScript) -> bool:
	return script.is_abstract()


func _collect(directory_path: String) -> Array[String]:
	var found: Array[String] = []
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		return found
	for name: String in directory.get_directories():
		found.append_array(_collect(directory_path.path_join(name)))
	for name: String in directory.get_files():
		if EXTENSIONS.has(name.get_extension()):
			found.append(directory_path.path_join(name))
	found.sort()
	return found
