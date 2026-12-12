extends GutTest
## Runner demonstration fixture. Only listed by tests/runner/suites/pass.json.


func test_demo_suite_passes() -> void:
	assert_eq(1 + 1, 2, "Arithmetic fixture must pass.")
