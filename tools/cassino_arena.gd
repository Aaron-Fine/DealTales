# SPDX-License-Identifier: MPL-2.0
extends SceneTree

const Teacher = preload("res://addons/dealtales/cassino/cassino_teacher.gd")
const Arena = preload("strategy_arena.gd")


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var players: Array[Teacher.Profile] = []
	for name: String in args.slice(0, 2):
		if not Teacher.Profile.has(name.to_upper()) or args[2] != "none":
			quit(1)
			return
		players.append(Teacher.Profile[name.to_upper()])
	for index: int in range(args[3].to_int(), args[4].to_int()):
		var row: Array[int] = [0, 0]
		for swap: int in 2:
			var game: CassinoRound = CassinoRound.new(
				DealRandom.from_seed(Arena._seed(index)), index % 2
			)
			while not game.finished:
				var seat: int = game.state.turn
				var choice: Teacher.Decision = Teacher.choose(
					Teacher.Observation.new(game), players[seat ^ swap]
				)
				if not game.commit(seat, choice.play).allowed:
					quit(1)
					return
			var score: CassinoScore = CassinoScore.new(game.state)
			for seat: int in 2:
				row[seat ^ swap] += score.points[seat]
		print("DEAL ", JSON.stringify(row))
	quit()
