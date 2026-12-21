# SPDX-License-Identifier: MPL-2.0
# Prints the traces of tests/support/port_trace.gd as JSON. It is run in a
# checkout of v0.2 (commit eb5e5e5) to write the record that
# tests/fixtures/v02_port_trace.json holds, and can be run in any later
# checkout to see what differs:
#
#   godot --headless --path <checkout> --script res://tools/record_port_trace.gd
#
# Copy this file and tests/support/port_trace.gd into the old checkout
# first. The JSON stands between the lines TRACE-BEGIN and TRACE-END.
extends SceneTree


func _initialize() -> void:
	var sessions: Dictionary[String, Array] = {}
	for entry: Vector2i in PortTrace.SESSIONS:
		var harness: HandHarness = HandHarness.started(PortTrace.setup(entry))
		harness.play_out()
		sessions[PortTrace.key(entry)] = PortTrace.session(harness)
	var matches: Dictionary[String, Array] = {}
	for entry: Vector2i in PortTrace.MATCHES:
		matches[PortTrace.key(entry)] = PortTrace.played(
			HeartsRunner.new().run(PortTrace.setup(entry))
		)
	print("TRACE-BEGIN")
	print(JSON.stringify({"sessions": sessions, "matches": matches}, "\t"))
	print("TRACE-END")
	quit(0)
