# SPDX-License-Identifier: MPL-2.0
# Seeded invariant runs over generated legal hands. Run through
# `just test-random`. Arguments after `--`: --count=N and --start=N.
# Every run picks one of 108 policy combinations and one of 81 profile
# assignments. Every RESUME_EVERY-th run also plays a three-hand match
# twice, straight through and from a stored snapshot, and compares them.
# Prints every failing run with its ruleset, deal and actions. Exits 1 when
# a run failed, when the arguments are not usable, or when the number of
# runs completed is not the number asked for.
extends SceneTree

const RESUME_EVERY: int = 20


func _initialize() -> void:
	var asked: RandomRunRange = RandomRunRange.parse(OS.get_cmdline_user_args())
	if asked.error != "":
		printerr("test-random: %s" % asked.error)
		quit(1)
		return
	var failed: int = 0
	var completed: int = 0
	var resumed: int = 0
	var began: int = Time.get_ticks_msec()
	for run_index: int in range(asked.start, asked.start + asked.count):
		var failure: String = HeartsInvariants.check_run(run_index)
		completed += 1
		if failure == "" and run_index % RESUME_EVERY == 0:
			resumed += 1
			failure = ResumeCheck.check_run(run_index)
		if failure != "":
			failed += 1
			printerr(failure)
	var seconds: float = (Time.get_ticks_msec() - began) / 1000.0
	print(
		(
			"test-random: %d of %d runs from %d, %d resumed from a snapshot, %d failed, %.1f s"
			% [completed, asked.count, asked.start, resumed, failed, seconds]
		)
	)
	quit(1 if failed > 0 or completed != asked.count else 0)
