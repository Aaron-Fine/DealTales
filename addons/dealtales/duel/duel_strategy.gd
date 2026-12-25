# SPDX-License-Identifier: MPL-2.0
@abstract class_name DuelStrategy
extends RefCounted
## How somebody plays one game. It sees a [DuelView] of its own side
## and answers with a legal move and its reason. The same view always gets
## the same answer. The shipped one is [DuelPlanner].

@abstract func choose(view: DuelView) -> DuelChoice
