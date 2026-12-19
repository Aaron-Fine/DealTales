# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## I01: the add-on references no card, dialogue or test plug-in.

const ADDON_ROOT: String = "res://addons/dealtales"
const PLUGIN_ROOTS: Array[String] = [
	"res://addons/simple_cards", "res://addons/dialogue_manager", "res://addons/gdUnit4"
]
const PLUGIN_PATH_WORDS: Array[String] = [
	"simple_cards", "dialogue_manager", "gdUnit4", "CardGlobal", "DialogueManager", "GdUnit"
]
const KNOWN_PLUGIN_CLASSES: Array[String] = [
	"Card",
	"CardHand",
	"CardContainer",
	"CardLayout",
	"DialogueLabel",
	"DialogueLine",
	"DialogueResource",
	"GdUnitTestSuite",
]


func test_plugin_class_names_are_collected_from_the_pinned_sources() -> void:
	var names: Array[String] = _plugin_class_names()
	assert_int(names.size()).is_greater(100)
	for known: String in KNOWN_PLUGIN_CLASSES:
		assert_bool(names.has(known)).is_true()


func test_addon_mentions_no_plugin_class_autoload_or_path() -> void:
	var words: Array[String] = _plugin_class_names()
	words.append_array(PLUGIN_PATH_WORDS)
	var files: Array[String] = _files_under(ADDON_ROOT, ["gd", "tres", "tscn", "cfg"])
	assert_int(files.size()).is_greater(20)
	var matches: Array[String] = []
	for path: String in files:
		var text: String = FileAccess.get_file_as_string(path)
		for word: String in words:
			var pattern: RegEx = RegEx.create_from_string("\\b%s\\b" % word)
			if pattern.search(text) != null:
				matches.append("%s mentions %s" % [path, word])
	assert_array(matches).is_empty()


func test_the_scan_catches_a_plugin_reference() -> void:
	var pattern: RegEx = RegEx.create_from_string("\\bCardHand\\b")
	assert_object(pattern.search("var hand: CardHand = null")).is_not_null()
	assert_object(pattern.search("var hand: PlayingCardHandful = null")).is_null()


func test_ports_are_abstract_and_scene_free() -> void:
	var table_script: GDScript = load("res://addons/dealtales/lesson/table_view.gd")
	var lines_script: GDScript = load("res://addons/dealtales/lesson/line_presenter.gd")
	var session_script: GDScript = load("res://addons/dealtales/lesson/lesson_session.gd")
	assert_bool(table_script.is_abstract()).is_true()
	assert_bool(lines_script.is_abstract()).is_true()
	assert_str(String(table_script.get_instance_base_type())).is_equal("RefCounted")
	assert_str(String(lines_script.get_instance_base_type())).is_equal("RefCounted")
	assert_str(String(session_script.get_instance_base_type())).is_equal("RefCounted")


func test_no_addon_script_extends_a_node() -> void:
	for path: String in _files_under(ADDON_ROOT, ["gd"]):
		var script: GDScript = load(path)
		var base: StringName = script.get_instance_base_type()
		assert_bool(ClassDB.is_parent_class(base, &"Node")).is_false()


func test_new_source_files_carry_the_spdx_header() -> void:
	var roots: Array[String] = [ADDON_ROOT, "res://tests", "res://tools"]
	for root_path: String in roots:
		for path: String in _files_under(root_path, ["gd"]):
			var first_line: String = FileAccess.get_file_as_string(path).get_slice("\n", 0)
			assert_str(first_line).is_equal("# SPDX-License-Identifier: MPL-2.0")


func _plugin_class_names() -> Array[String]:
	var names: Array[String] = []
	var declaration: RegEx = RegEx.create_from_string("(?m)^class_name\\s+(\\w+)")
	for root_path: String in PLUGIN_ROOTS:
		for path: String in _files_under(root_path, ["gd"]):
			var text: String = FileAccess.get_file_as_string(path)
			for found: RegExMatch in declaration.search_all(text):
				if not names.has(found.get_string(1)):
					names.append(found.get_string(1))
	return names


func _files_under(directory_path: String, extensions: Array[String]) -> Array[String]:
	var found: Array[String] = []
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		return found
	for child: String in directory.get_directories():
		found.append_array(_files_under(directory_path.path_join(child), extensions))
	for file_name: String in directory.get_files():
		if extensions.has(file_name.get_extension()):
			found.append(directory_path.path_join(file_name))
	return found
