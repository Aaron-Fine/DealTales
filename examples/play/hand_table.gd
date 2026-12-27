# SPDX-License-Identifier: MPL-2.0
class_name HandTable
extends HandTableView
## [HandTableView] adapter for Simple Cards v2. It forwards every request to
## a [HandBoard] and a [HandHud] and tags what the board reports with the
## step ID the session handed over. Legality, turn order and the score stay
## in the session: every pick and every offer is reported, legal or not.
##
## The bots of a full hand play without a line, so this adapter paces them
## through the board's waits. It reports nothing before it is asked and
## nothing for a request the session has since replaced.

var board: HandBoard:
	get:
		return _board

var hud: HandHud:
	get:
		return _hud

var _board: HandBoard
var _hud: HandHud
var _room: TableRoom
var _play_step_id: int = -1
var _pass_step_id: int = -1
var _pass_seen: bool = false
var _collecting: TableSnapshot
var _passing: PassView


func _init(hand_board: HandBoard, hand_hud: HandHud, table_room: TableRoom) -> void:
	_board = hand_board
	_room = table_room
	_hud = hand_hud
	_board.card_picked.connect(_on_card_picked)
	_board.pass_offered.connect(_on_pass_offered)
	_board.play_finished.connect(report_play_animated)
	_board.pass_finished.connect(_on_pass_finished)
	_board.collect_finished.connect(_on_collect_finished)
	_board.caption_changed.connect(_hud.set_caption)
	_hud.hearts_broke.connect(_on_hearts_broke)


## The heart breaks beside the line that says so.
func _on_hearts_broke() -> void:
	_board.break_hearts(_hud.words.hearts_fact_point(HandBoard.HEART_REACH))


func show_table(view: TableSnapshot) -> void:
	_play_step_id = -1
	_pass_step_id = -1
	_pass_seen = false
	_collecting = null
	_passing = null
	_room.calm_down()
	_room.watch(HandBoard.TRICK_CENTER)
	_hud.hide_scores()
	_hud.set_pass_text("")
	_hud.show_turn(-1)
	_hud.show_view(view)
	_board.rebuild(view)


func raise_highlights(cards: Array[PlayingCard]) -> void:
	var card_ids: Array[StringName] = []
	for card: PlayingCard in cards:
		card_ids.append(card.id)
	_board.set_highlights(card_ids)


func clear_highlights() -> void:
	var none: Array[StringName] = []
	_board.set_highlights(none)


func enable_input(step_id: int, options: Array[RuleResult]) -> void:
	_play_step_id = step_id
	_note_no_pass()
	_turn_to(Hearts.Seat.LEARNER)
	_board.enable_play_input(options)


func lock_input() -> void:
	_play_step_id = -1
	_pass_step_id = -1
	_board.lock_input()


func animate_play(step_id: int, play: TrickPlay) -> void:
	_note_no_pass()
	_room.calm_down()
	_turn_to(play.seat)
	_board.play_card(step_id, play.seat, play.card)


func clear_trick() -> void:
	_board.clear_trick()


func enable_pass_input(step_id: int, request: PassRequest) -> void:
	_pass_step_id = step_id
	_pass_seen = true
	_hud.set_pass_text(
		(
			"Pass %d %s, to %s"
			% [
				request.count,
				HandText.DIRECTION_TEXTS[request.direction],
				HandText.seat_name(request.target)
			]
		)
	)
	_hud.show_turn(-1)
	_board.enable_pass_input()


func animate_pass(step_id: int, view: PassView) -> void:
	_passing = view
	_board.pass_cards(step_id, view)


func collect_trick(step_id: int, trick: TrickResult, view: TableSnapshot) -> void:
	_collecting = view
	_hud.show_turn(-1)
	_room.watch(HandBoard.SEAT_ANCHORS[trick.winner])
	_room.set_mood(
		HandText.seat_name(trick.winner),
		CharacterArt.Mood.RUEFUL if trick.points > 0 else CharacterArt.Mood.CALM
	)
	_board.collect(step_id, trick)


func show_scores(board_view: ScoreBoard) -> void:
	_board.skipping = false
	_hud.show_turn(-1)
	_hud.show_scores(board_view)
	_room.calm_down()
	for seat: Hearts.Seat in board_view.leaders:
		_room.set_mood(HandText.seat_name(seat), CharacterArt.Mood.PLEASED)
	if board_view.has_shooter:
		_board.celebrate_moon()
	elif board_view.match_over:
		_board.sound.play(TableSound.FAN, -14.0, 0.84)
		_board.sound.play(TableSound.TICK, -14.0, 1.18)


## Everybody looks at whoever plays.
func _turn_to(seat: Hearts.Seat) -> void:
	_hud.show_turn(seat)
	_room.watch(HandBoard.SEAT_ANCHORS[seat], HandText.seat_name(seat))


## The first play of a hand that asked for no pass says so.
func _note_no_pass() -> void:
	if not _pass_seen:
		_pass_seen = true
		_hud.set_pass_text("No pass this hand")


func _on_card_picked(card_id: StringName) -> void:
	if _play_step_id >= 0:
		report_card_chosen(_play_step_id, card_id)


func _on_pass_offered(card_ids: Array[StringName]) -> void:
	if _pass_step_id >= 0:
		report_pass_chosen(_pass_step_id, card_ids)


func _on_pass_finished(token: int) -> void:
	if _passing != null:
		_hud.show_view(_passing.after)
	_passing = null
	report_pass_animated(token)


func _on_collect_finished(token: int) -> void:
	if _collecting != null:
		_hud.show_view(_collecting)
	_collecting = null
	report_trick_collected(token)
