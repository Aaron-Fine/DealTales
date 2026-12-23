# SPDX-License-Identifier: MPL-2.0
@abstract class_name DuelStrategy
extends RefCounted
## How one character plays one game. It sees a [DuelView] of its own side
## and answers with a legal move and its reason. The same view always gets
## the same answer.

var character: Duel.Character = Duel.Character.JAMES

@abstract func choose(view: DuelView) -> DuelChoice
