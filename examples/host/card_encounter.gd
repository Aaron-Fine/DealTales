# SPDX-License-Identifier: MPL-2.0
class_name CardEncounter
extends Resource
## One authorable scene beat. Keep mutable state in the novel's save slot.
enum Game {
	HEARTS = 0,
	CASSINO = Duel.GameId.CASSINO,
	CRIBBAGE = Duel.GameId.CRIBBAGE,
	GIN = Duel.GameId.GIN
}

@export var encounter_id: StringName
@export var game: Game = Game.HEARTS
@export var opponent: Duel.Character = Duel.Character.WILLIAM
@export var commentary: Commentary.Level = Commentary.Level.FULL
@export var show_hands: bool = false
## Zero rolls a new deal. Set a positive value for a scripted encounter.
@export var fixed_seed: int = 0
@export_range(1, 20) var hearts_hands: int = 1
## Zero uses the game's usual target. A value outside its menu is refused.
@export var duel_target: int = 0
@export_group("Story destinations")
@export var on_win: StringName = &"won"
@export var on_loss: StringName = &"lost"
@export var on_tie: StringName = &"tied"


func destination(outcome: StoryTable.Outcome) -> StringName:
	match outcome:
		StoryTable.Outcome.WON:
			return on_win
		StoryTable.Outcome.TIED:
			return on_tie
	return on_loss


func play(host: StoryTable, saved: Dictionary = {}) -> bool:
	if encounter_id == &"" or fixed_seed < 0 or not Game.values().has(game):
		return false
	if not saved.is_empty():
		var expected: String = (
			"hearts" if game == Game.HEARTS else String(Duel.GAME_KEYS[game as Duel.GameId])
		)
		return saved.get("game") == expected and host.resume(encounter_id, saved)
	var number: int = fixed_seed if fixed_seed > 0 else randi_range(1, 999999999)
	if game == Game.HEARTS:
		var shown: Hearts.Visibility = (
			Hearts.Visibility.OPEN if show_hands else Hearts.Visibility.CONCEALED
		)
		var hand: HandSetup = HandSetup.seeded(
			HeartsSettings.default_ruleset(), number, shown, MatchLength.fixed_hands(hearts_hands)
		)
		hand.profiles = ProfileAssignment.teaching()
		hand.commentary = commentary
		return host.start_hearts(encounter_id, hand)
	var setup: DuelSetup = DuelSetup.of(game as Duel.GameId, number)
	setup.opponent = opponent
	setup.face_up = show_hands
	setup.commentary = commentary
	if duel_target != 0 and not setup.rules.choose(&"target", duel_target):
		return false
	return host.start_duel(encounter_id, setup)
