# SPDX-License-Identifier: MPL-2.0
class_name HeartsFixture
extends Resource
## A fixed starting position. Read-only scenario data.
##
## Holds no penalties, scripted moves or expected results. Those belong to
## the ruleset, the strategies and the test assertions.

const LAST_CLUB_PATH: String = "res://addons/dealtales/hearts/hearts_last_club.tres"

## Stable scenario ID, for example [code]hearts.last_club[/code].
@export var fixture_id: StringName = &""
## One entry per seat in [enum Hearts.Seat] order. Each holds card IDs as
## [PlayingCard] defines them.
@export var hands: Array[PackedStringArray] = []
@export var leader: Hearts.Seat = Hearts.Seat.WILLIAM
@export var hearts_broken: bool = false
@export var concept_ids: Array[StringName] = []
@export var ruleset: HeartsRuleset
