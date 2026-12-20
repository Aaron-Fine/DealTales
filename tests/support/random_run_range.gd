# SPDX-License-Identifier: MPL-2.0
class_name RandomRunRange
extends RefCounted
## The runs `just test-random` is asked for, read from its arguments and
## checked before any run starts.

const DEFAULT_COUNT: int = 10000
const MAX_COUNT: int = 1000000
const MAX_INDEX: int = 1000000000

var start: int = 0
var count: int = DEFAULT_COUNT
## Empty when the range is usable.
var error: String = ""


## Reads [code]--count=N[/code] and [code]--start=N[/code]. Anything else,
## a value that is not a whole number, a count below one or a range that
## leaves the supported indexes is an error.
static func parse(arguments: PackedStringArray) -> RandomRunRange:
	var asked: RandomRunRange = RandomRunRange.new()
	for argument: String in arguments:
		var parts: PackedStringArray = argument.split("=")
		if parts.size() != 2 or not parts[1].is_valid_int():
			asked.error = "cannot read '%s': use --count=N and --start=N" % argument
		elif parts[0] == "--count":
			asked.count = parts[1].to_int()
		elif parts[0] == "--start":
			asked.start = parts[1].to_int()
		else:
			asked.error = "unknown argument '%s': use --count=N and --start=N" % argument
		if asked.error != "":
			return asked
	if asked.count < 1 or asked.count > MAX_COUNT:
		asked.error = "count must be 1 to %d, got %d" % [MAX_COUNT, asked.count]
	elif asked.start < 0 or asked.start + asked.count > MAX_INDEX:
		asked.error = "runs must lie in 0 to %d, got start %d" % [MAX_INDEX, asked.start]
	return asked
