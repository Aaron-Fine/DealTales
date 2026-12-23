# SPDX-License-Identifier: MPL-2.0
class_name PressGuard
extends Node
## Keeps the second half of a double press off the learner's cards.
##
## The press that answers a line can open the learner's turn at once, with a
## card already focused or under the pointer. The press that follows then
## meets that card. A table calls [method restart] when its hand opens and
## [method watch] for each card, and drops a click [method is_early] names.
## The balloon guards its lines the same way.

## Presses that begin this soon after the hand opens play nothing.
var seconds: float = 0.25

var _open_seconds: float = 0.0
## True when the press now held on a card began too soon.
var _early: bool = false


## The hand opens now.
func restart() -> void:
	_open_seconds = 0.0


func watch(card: Card) -> void:
	card.button_down.connect(_on_button_down)


## True while a press that begins now would be dropped.
func is_guarding() -> bool:
	return _open_seconds < seconds


## True when the click being reported came from a press that began too
## soon, however late it was let go.
func is_early() -> bool:
	return _early


func _on_button_down() -> void:
	_early = is_guarding()


func _process(delta: float) -> void:
	# Scene time, so the guard keeps pace with animations and tree timers.
	if is_guarding():
		_open_seconds += delta
