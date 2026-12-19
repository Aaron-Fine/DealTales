# SPDX-License-Identifier: MPL-2.0
class_name HeartsRuleset
extends Resource
## Names a Hearts convention and supplies its point values.
##
## The shipped asset is [code]hearts_lesson.tres[/code]. A session validates
## the resource once and copies the values into a [HeartsRulesSnapshot]. It
## never reads this resource again.

const LESSON_PATH: String = "res://addons/dealtales/hearts/hearts_lesson.tres"
const KNOWN_ID: StringName = &"hearts.lesson"
const SUPPORTED_REVISIONS: Array[int] = [1]

@export var ruleset_id: StringName = &"hearts.lesson"
@export var revision: int = 1
@export var heart_points: int = 1
@export var queen_of_spades_points: int = 13
