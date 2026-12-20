# SPDX-License-Identifier: MPL-2.0
# Seeded invariant runs over generated legal hands. Run through
# `just test-random`. Arguments after `--`: --count=N and --start=N.
# Prints every failing run with its ruleset, deal and actions and exits 1.
extends SceneTree

const DEFAULT_COUNT: int = 10000


func _initialize() -> void:
	var count: int = DEFAULT_COUNT
	var start: int = 0
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--count="):
			count = argument.trim_prefix("--count=").to_int()
		elif argument.begins_with("--start="):
			start = argument.trim_prefix("--start=").to_int()
	var failed: int = 0
	var began: int = Time.get_ticks_msec()
	for run_index: int in range(start, start + count):
		var failure: String = HeartsInvariants.check_run(run_index)
		if failure != "":
			failed += 1
			printerr(failure)
	var seconds: float = (Time.get_ticks_msec() - began) / 1000.0
	print("test-random: %d runs from %d, %d failed, %.1f s" % [count, start, failed, seconds])
	quit(1 if failed > 0 or count <= 0 else 0)
