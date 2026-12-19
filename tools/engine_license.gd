# SPDX-License-Identifier: MPL-2.0
# Writes the engine's own license text and its third-party notices to the
# file named after `--`, so an export can carry them beside the binary.
extends SceneTree


func _initialize() -> void:
	var arguments: PackedStringArray = OS.get_cmdline_user_args()
	if arguments.is_empty():
		printerr("ERROR: engine_license.gd needs an output path after --")
		quit(1)
		return
	var text: String = (
		"Godot Engine %s\n\n%s\n" % [Engine.get_version_info()["string"], Engine.get_license_text()]
	)
	for entry: Dictionary in Engine.get_copyright_info():
		text += "\n%s\n" % entry["name"]
		var parts: Array = entry["parts"]
		for part: Dictionary in parts:
			var holders: Array = part["copyright"]
			for holder: String in holders:
				text += "  Copyright %s\n" % holder
			text += "  License: %s\n" % part["license"]
	var licenses: Dictionary = Engine.get_license_info()
	for license_name: String in licenses:
		text += "\n--- %s ---\n%s\n" % [license_name, licenses[license_name]]
	var file: FileAccess = FileAccess.open(arguments[0], FileAccess.WRITE)
	if file == null:
		printerr("ERROR: cannot write %s" % arguments[0])
		quit(1)
		return
	file.store_string(text)
	file.close()
	quit(0)
