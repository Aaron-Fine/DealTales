# SPDX-License-Identifier: MPL-2.0
class_name DuelMark
extends RefCounted
## Where a match stands at the start of a deal.

var random_state: int = 1
var scores: Array[int] = [0, 0]
var dealer: Duel.Seat = Duel.Seat.LEARNER
var deal_number: int = 1
