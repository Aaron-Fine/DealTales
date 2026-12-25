# SPDX-License-Identifier: MPL-2.0
# What each technique of the two-player games is worth. Run through
# `just bench-techniques`. Arguments after `--`: --game=KEY, --seconds=N,
# --who=james|william|emily (Emily if left out) and --shard=N for other
# deals. --only=KEY,KEY names the techniques to measure, and rivals the other
# two players. Every technique plays against the same player without it. Each deal
# is played twice with the sides changed, so luck of the cards evens out.
extends SceneTree


func _initialize() -> void:
	var asked: Dictionary[String, String] = {
		"game": "cassino", "who": "emily", "seconds": "50", "shard": "0", "only": ""
	}
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=")
		asked[parts[0]] = parts[1] if parts.size() > 1 else ""
	var game: Duel.GameId = Duel.GAME_KEYS.find_key(StringName(asked["game"]))
	var who: Duel.Character = Duel.CHARACTER_KEYS.find_key(StringName(asked["who"]))
	var whole: DuelProfile = DuelKit.profile(game, who)
	var rivals: Array[DuelProfile] = []
	var names: PackedStringArray = PackedStringArray()
	var only: PackedStringArray = asked["only"].split(",", false)
	for technique: DuelTechnique in whole.techniques():
		if not only.is_empty() and not only.has(String(technique.key)):
			continue
		rivals.append(whole.without(technique.key))
		names.append("without %s" % technique.key)
	for other: Duel.Character in Duel.characters():
		if other != who and (only.is_empty() or only.has("rivals")):
			rivals.append(DuelKit.profile(game, other))
			names.append("against %s" % Duel.CHARACTER_KEYS[other])
	var until: int = Time.get_ticks_msec() + asked["seconds"].to_int() * 1000
	var first: int = asked["shard"].to_int() * 100000 + 1
	var wins: PackedInt32Array = PackedInt32Array()
	var margins: PackedInt32Array = PackedInt32Array()
	wins.resize(rivals.size())
	margins.resize(rivals.size())
	var pairs: int = 0
	while Time.get_ticks_msec() < until:
		for index: int in range(rivals.size()):
			for swapped: bool in [false, true]:
				var margin: int = _margin(game, first + pairs, whole, rivals[index], swapped)
				margins[index] += margin
				wins[index] += 1 if margin > 0 else 0
		pairs += 1
	for index: int in range(rivals.size()):
		print(
			(
				"%s %s %d wins of %d, margin sum %d"
				% [Duel.GAME_KEYS[game], names[index], wins[index], pairs * 2, margins[index]]
			)
		)
	quit(0 if pairs > 0 else 1)


## How far [param mine] won by, in points of the match.
func _margin(
	game: Duel.GameId, match_seed: int, mine: DuelProfile, theirs: DuelProfile, swapped: bool
) -> int:
	var setup: DuelSetup = DuelSetup.of(game, match_seed)
	setup.commentary = Commentary.Level.OFF
	setup.opponent_profile = mine if swapped else theirs
	var result: DuelResult = DuelRunner.play_as(setup, theirs if swapped else mine)
	if result == null:
		printerr("a match did not end: %s %d" % [Duel.GAME_KEYS[game], match_seed])
		return 0
	var margin: int = result.scores[Duel.Seat.LEARNER] - result.scores[Duel.Seat.OPPONENT]
	return -margin if swapped else margin
