# SPDX-License-Identifier: MPL-2.0
class_name SimpleCardsTable
extends TableView
## [TableView] adapter for Simple Cards v2. It forwards every request to a
## [TableBoard] and tags what the board reports with the step ID the session
## handed over. Legality and turn order stay in the session: every pick is
## reported, legal or not.

var board: TableBoard:
	get:
		return _board

var _board: TableBoard
var _input_step_id: int = -1


func _init(table_board: TableBoard) -> void:
	_board = table_board
	_board.card_picked.connect(_on_card_picked)
	_board.play_finished.connect(_on_play_finished)


func show_table(view: TableSnapshot) -> void:
	_input_step_id = -1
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
	_input_step_id = step_id
	_board.enable_input(options)


func lock_input() -> void:
	_input_step_id = -1
	_board.lock_input()


func animate_play(step_id: int, play: TrickPlay) -> void:
	_board.play_card(step_id, play.seat, play.card.id)


func clear_trick() -> void:
	_board.clear_trick()


func _on_card_picked(card_id: StringName) -> void:
	if _input_step_id >= 0:
		report_card_chosen(_input_step_id, card_id)


func _on_play_finished(token: int) -> void:
	report_play_animated(token)
