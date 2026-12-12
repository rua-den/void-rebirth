extends GutTest
## Deliberate negative control. Never include this in the normal passing suite.


func test_intentional_failure_returns_nonzero() -> void:
	assert_true(false, "F00_INTENTIONAL_FAILURE: this isolated control must fail.")
