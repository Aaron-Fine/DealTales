# SPDX-License-Identifier: MPL-2.0
@abstract class_name TableView
extends RefCounted
## Port: the table a lesson is shown on.
##
## The session decides everything. An adapter draws what it is told and
## reports what the learner did. It never judges legality and never moves a
## card on its own. Report back through [method report_card_chosen] and
## [method report_play_animated], passing the step ID the request carried.
## The session ignores a report whose step ID is not the current one.

## The learner wants to play a card. [param card_id] is a [PlayingCard] ID
## as the adapter read it. The session validates it.
signal card_chosen(step_id: int, card_id: StringName)

## The animation started by [method animate_play] has finished.
signal play_animated(step_id: int)

## Show a permitted view of the whole table, replacing anything shown
## before. Called at the start of a run and after a restart.
@abstract func show_table(view: TableSnapshot) -> void

## Raise exactly these cards as teaching evidence. Cards raised earlier and
## not listed here go back down. Keep this distinct from keyboard focus.
@abstract func raise_highlights(cards: Array[PlayingCard]) -> void

@abstract func clear_highlights() -> void

## Let the learner pick a card. [param options] holds one result per learner
## card with its playability and restriction, for focus text. Report every
## pick, legal or not. The session refuses illegal ones.
@abstract func enable_input(step_id: int, options: Array[RuleResult]) -> void

@abstract func lock_input() -> void

## Move one committed card from its hand to the trick, then report
## completion with the same step ID.
@abstract func animate_play(step_id: int, play: TrickPlay) -> void

## Remove the settled trick from the table.
@abstract func clear_trick() -> void


func report_card_chosen(step_id: int, card_id: StringName) -> void:
	card_chosen.emit(step_id, card_id)


func report_play_animated(step_id: int) -> void:
	play_animated.emit(step_id)
