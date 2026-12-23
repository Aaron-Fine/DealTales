# SPDX-License-Identifier: MPL-2.0
@abstract class_name DuelTechnique
extends RefCounted
## One idea about how to play a two-player game, such as “keep a card that
## has a partner”. A [DuelProfile] stacks several and a [DuelPlanner] adds
## up what they say.
##
## A technique values every move in the points of its game, so that ideas
## which pull against each other can be weighed. It sees only a
## [DuelOutlook], which holds what its side may know, and keeps nothing
## between two calls: one technique may serve any number of players.
##
## To add one, extend this class anywhere, in a host's own project too, and
## hand it to [method DuelProfile.with_technique].

## Names the technique in a profile, and its reasons unless it gives others.
var key: StringName = &""
## What the rules page calls it, and the idea in one sentence or two.
var title: String = ""
var idea: String = ""

## How much [param move] is worth by this idea alone. Only differences
## between moves count, so a technique with no opinion returns zero for all.
@abstract func value(outlook: DuelOutlook, move: DuelMove) -> float


## How much the idea counts right now, one being as usual. This is where a
## technique adapts: to the score, to the stage of the deal or to what the
## other side has shown. It must not depend on the move.
func matters(_outlook: DuelOutlook) -> float:
	return 1.0


## Why this idea leads to [param move], or null when it has nothing true
## and useful to say of it. [param instead] is the move the player would
## have made without this technique, or null when it changed nothing.
func explain(_outlook: DuelOutlook, _move: DuelMove, _instead: DuelMove) -> DuelChoice:
	return null


## A choice with this technique's name on it.
func because(move: DuelMove, why: String, reason: StringName = key) -> DuelChoice:
	return DuelChoice.of(move, reason, why)
