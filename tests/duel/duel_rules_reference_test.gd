# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The rules pages of the three games: every page has words, no page is
## there twice, the numbers follow the options and the worked examples come
## to what the rules of the game say.


func test_every_page_has_words_under_every_option() -> void:
	for game: Duel.GameId in Duel.GAME_NAMES:
		for option: DuelOption in DuelKit.rules(game).options():
			for value: int in option.values:
				var rules: DuelRules = DuelKit.rules(game)
				rules.choose(option.id, value)
				var keys: Array[StringName] = []
				for entry: RuleReferenceEntry in DuelRulesReference.entries(rules):
					assert_array(keys).not_contains([entry.key])
					keys.append(entry.key)
					assert_str(entry.title).is_not_empty()
					assert_str(entry.text).is_not_empty().not_contains("%")
				# A game played only for gin has no knock, no lay-off and no undercut.
				assert_int(keys.size()).is_greater(5)


## The examples say what the game's own counters say of the same cards.
func test_the_worked_examples_come_to_known_numbers() -> void:
	var results: Dictionary[String, String] = {}
	for game: Duel.GameId in Duel.GAME_NAMES:
		for entry: RuleReferenceEntry in DuelRulesReference.entries(DuelKit.rules(game)):
			if entry.example == null:
				continue
			for row: RuleExample.Row in entry.example.rows:
				results[row.heading] = row.result
	assert_str(results["The best there is"]).contains("29")
	assert_str(results["Four cards and the starter"]).contains("makes 12")
	assert_str(results["Three of a kind"]).starts_with("12: ").contains("6")
	assert_str(results["A set"]).is_equal("Deadwood 0")
	assert_str(results["No run: the ace is low"]).is_equal("Deadwood 21")
	assert_str(results["The six fits the run or the set"]).is_equal("Deadwood 9")
	assert_str(results["Ready to knock"]).is_equal("Deadwood 1")
	assert_str(results["Gin"]).is_equal("Deadwood 0")


## A target of one point is how a match of one deal is stored. Nobody is told
## to be the first to 1.
func test_a_match_of_one_deal_is_called_that() -> void:
	for game: Duel.GameId in [Duel.GameId.CASSINO, Duel.GameId.GIN]:
		var target: StringName = (
			CassinoGame.TARGET if game == Duel.GameId.CASSINO else GinGame.TARGET
		)
		var rules: DuelRules = DuelKit.rules(game)
		for one_deal: bool in [true, false]:
			if one_deal:
				rules.choose(target, 1)
			else:
				rules = DuelKit.rules(game)
			var said: String = ""
			for key: StringName in DuelLessons.TEXTS:
				if key.begins_with("gin_" if game == Duel.GameId.GIN else "cassino_"):
					said += DuelLessons.text(key, rules)
			for entry: RuleReferenceEntry in DuelRulesReference.entries(rules):
				said += entry.text
			assert_bool(said.contains("One deal decides")).is_equal(one_deal)
			assert_bool(said.contains("first to 1 ")).is_false()
			assert_str(said).not_contains("{")
