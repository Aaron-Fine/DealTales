# SPDX-License-Identifier: MPL-2.0
class_name DuelTablePlayer
extends RefCounted
## Plays a two-player table through what a person can press: enabled cards,
## the buttons beside the hand and the waiting line. It never offers a move
## to the session itself, so a move the table cannot express is found here.

var stage: DuelStage
## The first thing that could not be done, or empty.
var fault: String = ""
var turns: int = 0


func _init(table: DuelStage) -> void:
	stage = table


## Runs the table until the learner may move, a deal is over or the match
## is. Reads every waiting line on the way.
func to_turn(most_frames: int = 4000) -> bool:
	for _frame: int in range(most_frames):
		if stage.result_panel != null or stage.is_choosing():
			return true
		if stage.balloon.is_waiting():
			stage.balloon.advance_requested.emit()
		elif stage.action_button(&"next") != null:
			return true
		stage._process(1.0)
	fault = "the table never came to rest"
	return false


## Makes a legal move by pressing what is on the table.
func make(move: DuelMove) -> bool:
	turns += 1
	match stage.setup.rules.game:
		Duel.GameId.CRIBBAGE:
			_cribbage(move)
		Duel.GameId.GIN:
			_gin(move)
		_:
			_cassino(move)
	if fault.is_empty() and stage.is_choosing():
		fault = "%s was not accepted: %s" % [move.fingerprint(), stage.story_text()]
	return fault.is_empty()


func press_card(card: PlayingCard) -> void:
	var node: DuelCard = stage.field.card_node(card)
	if node == null:
		fault = "%s is not on the table" % card.id
	elif node.disabled:
		fault = "%s cannot be pressed" % card.id
	else:
		node.pressed.emit()


func press_action(key: StringName) -> void:
	var button: Button = stage.action_button(key)
	if button == null or button.disabled:
		fault = "there is no way to press %s among %s" % [key, stage.action_texts()]
		return
	button.pressed.emit()


func _cribbage(move: DuelMove) -> void:
	match move.kind:
		CribbageGame.LAY_AWAY:
			for card: PlayingCard in move.cards:
				press_card(card)
			press_action(&"away")
		CribbageGame.PLAY:
			press_card(move.card)
		_:
			(stage as CribbageStage).say_more(move.amount)
			press_action(&"say")


func _gin(move: DuelMove) -> void:
	if move.card != null:
		press_card(move.card)
	press_action(move.kind)


func _cassino(move: DuelMove) -> void:
	var seen: CassinoView = stage.session.view() as CassinoView
	press_card(move.card)
	for card: PlayingCard in move.cards:
		press_card(card)
	for number: int in move.builds:
		press_card(seen.build(number).cards()[0])
	var key: StringName = move.kind
	if key == CassinoGame.BUILD:
		key = StringName("build_%d" % move.amount)
	press_action(key)
