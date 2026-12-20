# SPDX-License-Identifier: MPL-2.0
@abstract class_name HandTableView
extends TableView
## Port: a table that can show a whole hand. It adds the pass, the sweep of
## a finished trick and the score to [TableView].
##
## The same rules hold: the session decides, the adapter draws and reports.
## A concealed seat arrives as a count of card backs in a [TableSeatView].
## Its cards are never sent, so an adapter cannot turn one over early. A
## card a concealed seat plays arrives in [method TableView.animate_play]
## and is public from then on.

## The learner offers these cards as their pass. The session validates
## them. [param card_ids] are [PlayingCard] IDs as the adapter read them.
signal pass_chosen(step_id: int, card_ids: Array[StringName])

## The animation started by [method animate_pass] has finished.
signal pass_animated(step_id: int)

## The animation started by [method collect_trick] has finished.
signal trick_collected(step_id: int)

## Let the learner choose the cards of [param request]. Report every offer,
## valid or not, through [method report_pass_chosen]. The session refuses a
## bad one and the input stays open.
@abstract func enable_pass_input(step_id: int, request: PassRequest) -> void

## Show the pass moving and end on [member PassView.after], then report
## completion with the same step ID. Only the seats of
## [method PassView.is_shown] carry cards.
@abstract func animate_pass(step_id: int, view: PassView) -> void

## Move the settled trick to its winner and show [param view], which holds
## the points taken so far, then report completion with the same step ID.
@abstract func collect_trick(step_id: int, trick: TrickResult, view: TableSnapshot) -> void

## Show the score of a finished hand. No report is expected. A line that
## waits for the learner follows.
@abstract func show_scores(board: ScoreBoard) -> void


func report_pass_chosen(step_id: int, card_ids: Array[StringName]) -> void:
	pass_chosen.emit(step_id, card_ids)


func report_pass_animated(step_id: int) -> void:
	pass_animated.emit(step_id)


func report_trick_collected(step_id: int) -> void:
	trick_collected.emit(step_id)
