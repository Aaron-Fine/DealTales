# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite


func test_passes() -> void:
	assert_int(2 + 2).is_equal(4)
