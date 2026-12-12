extends GutTest
## Runner demonstration fixture for GUT inner test classes. Only listed by tests/runner/suites/inner.json.


class TestInner:
	extends GutTest

	func test_inner_class_passes() -> void:
		assert_true(true, "Inner class fixture must pass.")


func test_outer_passes() -> void:
	assert_eq(2, 2, "Outer fixture must pass.")
