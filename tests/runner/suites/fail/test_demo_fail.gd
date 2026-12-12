extends GutTest
## Deliberate failure for the suite runner. Only listed by tests/runner/suites/fail.json.


func test_demo_suite_fails() -> void:
	assert_eq(1, 2, "SUITE_INTENTIONAL_FAILURE: this fixture must fail.")
