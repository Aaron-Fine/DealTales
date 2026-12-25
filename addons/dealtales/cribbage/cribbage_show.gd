# SPDX-License-Identifier: MPL-2.0
class_name CribbageShow
extends DuelEvent
## A hand or the crib counted after the play: a [DuelEvent] that also
## holds the count itself, so a scene can go through it piece by piece.

var count: CribbageCount
var is_crib: bool = false
## What the learner said it was worth, or -1 when nobody asked.
var claimed: int = -1
