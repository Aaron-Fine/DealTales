# SPDX-License-Identifier: MPL-2.0
class_name PressGuard
extends RefCounted
## Keeps the second half of a double press off the learner's cards.
##
## The press that answers a line can open the learner's turn at once, with a
## card already focused or under the pointer. The press that follows then
## meets that card. A table calls [method restart] when its hand opens and
## [method watch] for each card, and drops a click [method is_early] names.
##
## The window is real time from the opening. Slow frames neither shorten nor
## stretch it, and a paused tree does not stop it: a press made after a
## pause is a deliberate one.

## Presses that begin this soon after the hand opens play nothing.
var seconds: float = 0.25

## When the hand opened, in microseconds since the engine started.
var _opened_at: int = 0
## True when the press now held on a card began too soon.
var _early: bool = false


## The hand opens now.
func restart() -> void:
	_opened_at = Time.get_ticks_usec()


func watch(card: Card) -> void:
	card.button_down.connect(_on_button_down)


## True while a press that begins now would be dropped.
func is_guarding() -> bool:
	return Time.get_ticks_usec() - _opened_at < seconds * 1000000.0


## True when the click being reported came from a press that began too
## soon, however late it was let go.
func is_early() -> bool:
	return _early


func _on_button_down() -> void:
	_early = is_guarding()
