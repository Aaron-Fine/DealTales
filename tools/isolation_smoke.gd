# SPDX-License-Identifier: MPL-2.0
# Plays both routes of the lesson and a headless match of each game in a project that
# contains nothing but addons/dealtales. `just test` copies the add-on into an empty project and
# runs this script there, so a hidden dependency on any plug-in fails here.
extends SceneTree


class SmokeTable:
	extends TableView
	var input_step_id: int = -1
	var animation_step_id: int = -1

	func show_table(_view: TableSnapshot) -> void:
		pass

	func raise_highlights(_cards: Array[PlayingCard]) -> void:
		pass

	func clear_highlights() -> void:
		pass

	func enable_input(step_id: int, _options: Array[RuleResult]) -> void:
		input_step_id = step_id

	func lock_input() -> void:
		pass

	func animate_play(step_id: int, _play: TrickPlay) -> void:
		animation_step_id = step_id

	func clear_trick() -> void:
		pass


class SmokeLines:
	extends LinePresenter
	var step_id: int = -1

	func present_line(line_step_id: int, _line: LessonLine) -> void:
		step_id = line_step_id

	func dismiss() -> void:
		pass


var _results: Array[LessonResult] = []


func _initialize() -> void:
	var failures: Array[String] = []
	if ProjectSettings.has_setting("autoload/CardGlobal"):
		failures.append("this project still declares plug-in autoloads")
	var five: LessonResult = _play("5C")
	var king: LessonResult = _play("KC")
	if (
		five == null
		or five.queen_recipient != Hearts.Seat.WILLIAM
		or five.score_delta(Hearts.Seat.WILLIAM) != 13
	):
		failures.append("5C route did not give William 13")
	if (
		king == null
		or king.queen_recipient != Hearts.Seat.LEARNER
		or king.score_delta(Hearts.Seat.LEARNER) != 13
	):
		failures.append("KC route did not give the learner 13")
	var runner: HeartsRunner = HeartsRunner.new()
	var played: MatchResult = runner.run(
		HandSetup.seeded(
			HeartsSettings.default_ruleset(),
			7,
			Hearts.Visibility.CONCEALED,
			MatchLength.fixed_hands(2)
		)
	)
	var queens: int = played.cues_of(NarrativeCue.QUEEN_TAKEN).size() if played != null else 0
	if played == null or played.hands_played != 2 or queens != 2:
		failures.append("the headless match did not play two hands: %s" % runner.failure)
	for game: Duel.GameId in Duel.games():
		if DuelRunner.play(DuelSetup.of(game, 7), Duel.Character.JAMES) == null:
			failures.append("a match of %s did not end" % Duel.GAME_NAMES[game])
	for failure: String in failures:
		printerr("ISOLATION FAILED: %s" % failure)
	print(
		(
			"isolation: played %d routes, a %d-hand match and three duels with no plug-in present"
			% [_results.size(), played.hands_played if played != null else 0]
		)
	)
	quit(1 if not failures.is_empty() or _results.size() != 2 else 0)


func _play(card_id: StringName) -> LessonResult:
	var table: SmokeTable = SmokeTable.new()
	var lines: SmokeLines = SmokeLines.new()
	var session: LessonSession = LessonSession.new(table, lines)
	var before: int = _results.size()
	session.finished.connect(_on_finished)
	var fixture: HeartsFixture = load(HeartsFixture.LAST_CLUB_PATH)
	if not session.start(fixture).is_ok():
		return null
	var guard: int = 0
	while session.observe().phase != LessonObservation.Phase.FINISHED and guard < 100:
		guard += 1
		match session.observe().phase:
			LessonObservation.Phase.LEARNER_INPUT:
				table.report_card_chosen(table.input_step_id, card_id)
			LessonObservation.Phase.ANIMATING:
				table.report_play_animated(table.animation_step_id)
			_:
				lines.report_advanced(lines.step_id)
	session.close()
	return _results.back() if _results.size() == before + 1 else null


func _on_finished(result: LessonResult) -> void:
	_results.append(result)
