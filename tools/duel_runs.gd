# SPDX-License-Identifier: MPL-2.0
# Seeded runs of Cassino, Cribbage and Gin Rummy. Run through
# `just test-duels`. Arguments after `--`: --count=N and --start=N. Checks
# every generated match step by step, then prints how the three characters
# fare against each other. Exits 1 when a run failed.
extends SceneTree

const LEAGUE_MATCHES: int = 24
const PAIRS: Array[Array] = [
	[Duel.Character.WILLIAM, Duel.Character.JAMES],
	[Duel.Character.EMILY, Duel.Character.JAMES],
	[Duel.Character.EMILY, Duel.Character.WILLIAM],
]


func _initialize() -> void:
	var asked: RandomRunRange = RandomRunRange.parse(OS.get_cmdline_user_args())
	if asked.error != "":
		printerr("test-duels: %s" % asked.error)
		quit(1)
		return
	var failed: int = 0
	var began: int = Time.get_ticks_msec()
	for run: int in range(asked.start, asked.start + asked.count):
		var problem: String = DuelInvariants.check_run(run)
		if problem != "":
			failed += 1
			printerr(problem)
	print(
		(
			"test-duels: %d runs from %d, %d failed, %.1f s"
			% [asked.count, asked.start, failed, (Time.get_ticks_msec() - began) / 1000.0]
		)
	)
	if asked.start == 0:
		for game: Duel.GameId in Duel.games():
			_league(game)
	quit(1 if failed > 0 else 0)


func _league(game: Duel.GameId) -> void:
	for row: Array in PAIRS:
		var pair: Array[Duel.Character] = []
		pair.assign(row)
		var wins: int = 0
		var began: int = Time.get_ticks_msec()
		for match_seed: int in range(LEAGUE_MATCHES):
			var setup: DuelSetup = DuelSetup.of(game, match_seed + 1)
			setup.rules.choose(&"target", setup.rules.option(&"target").values[1])
			setup.opponent = pair[1]
			setup.commentary = Commentary.Level.OFF
			var result: DuelResult = DuelRunner.play(setup, pair[0])
			if result == null:
				printerr("a match of %s did not end" % Duel.GAME_KEYS[game])
				quit(1)
				return
			wins += 1 if result.learner_won() else 0
		print(
			(
				"%s: %s beat %s %d of %d, %.2f s a match"
				% [
					Duel.GAME_NAMES[game],
					Duel.CHARACTER_NAMES[pair[0]],
					Duel.CHARACTER_NAMES[pair[1]],
					wins,
					LEAGUE_MATCHES,
					(Time.get_ticks_msec() - began) / 1000.0 / LEAGUE_MATCHES
				]
			)
		)
