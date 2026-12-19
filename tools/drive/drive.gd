# SPDX-License-Identifier: MPL-2.0
# Entry point for the scripted rendered run. `just screenshot` uses it on
# the project under Xvfb. An export template has no --script option, so
# `just export-play` starts driver.gd in the exported build another way,
# described in tools/dev.py (stage_export_drive).
#
# Arguments after `--`:
#   --scene=lesson|host       which example to run (default lesson)
#   --route=king|five         the learner's first choice (default king)
#   --input=pointer|keyboard  how the learner plays (default pointer)
#   --shots=DIR               where to save PNG files (omit to save none)
#
# A display is required. Headless runs do not deliver pointer events to
# Simple Cards.
#
# This file must not name any project class. A --script main loop is
# compiled before the autoloads exist, and the example scripts refer to the
# plug-in autoloads. The driver itself is loaded once the tree is running.
extends SceneTree


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var own: Script = get_script()
	var driver_script: GDScript = (
		load(own.resource_path.get_base_dir().path_join("driver.gd")) as GDScript
	)
	if driver_script == null or not driver_script.can_instantiate():
		printerr("DRIVE FAILED: could not load the driver script")
		quit(1)
		return
	var driver: Node = driver_script.new()
	driver.name = "Driver"
	root.add_child(driver)
