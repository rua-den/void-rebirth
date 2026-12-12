class_name StepEnvelope
extends RefCounted
## Explicit step metadata: step index, generation, positive finite duration in seconds and an
## ordered list of intent headers. Caller order is preserved exactly; duplicate or
## out-of-order sequences are rejected, never sorted. No clock, timer or tick rate is implied
## and no intent is executed.

var step_index: int = 0
var generation: int = 0
var delta_seconds: float = 0.0
var intents: Array[IntentHeader] = []


static func create(
	p_step_index: int, p_generation: int, p_delta_seconds: float, p_intents: Array[IntentHeader]
) -> StepEnvelope:
	var envelope := StepEnvelope.new()
	envelope.step_index = p_step_index
	envelope.generation = p_generation
	envelope.delta_seconds = p_delta_seconds
	for header: IntentHeader in p_intents:
		envelope.intents.append(header.duplicate_header())
	return envelope


func duplicate_envelope() -> StepEnvelope:
	return StepEnvelope.create(step_index, generation, delta_seconds, intents)


func equals(other: StepEnvelope) -> bool:
	if (
		other == null
		or step_index != other.step_index
		or generation != other.generation
		or delta_seconds != other.delta_seconds
		or intents.size() != other.intents.size()
	):
		return false
	for index: int in intents.size():
		if not intents[index].equals(other.intents[index]):
			return false
	return true


func source_label() -> String:
	return "step:%d" % step_index


func validate() -> ValidationResult:
	var source: String = source_label()
	var result := ValidationResult.new()
	if step_index < 0:
		result.add(
			ValidationResult.CODE_NEGATIVE, source, "step_index", "Step index must be nonnegative."
		)
	if generation < 0:
		result.add(
			ValidationResult.CODE_NEGATIVE, source, "generation", "Generation must be nonnegative."
		)
	if not is_finite(delta_seconds):
		result.add(
			ValidationResult.CODE_NOT_FINITE, source, "delta_seconds", "Duration must be finite."
		)
	elif delta_seconds <= 0.0:
		result.add(
			ValidationResult.CODE_NOT_POSITIVE, source, "delta_seconds", "Duration must be positive."
		)
	var previous: int = -1
	var has_previous: bool = false
	for index: int in intents.size():
		var path: String = "intents[%d]" % index
		var header: IntentHeader = intents[index]
		if header == null:
			result.add(
				ValidationResult.CODE_NULL_VALUE, source, path, "Intent header must not be null."
			)
			continue
		result.merge(header.validate(source, path))
		if has_previous:
			if header.sequence == previous:
				result.add(
					ValidationResult.CODE_DUPLICATE_SEQUENCE,
					source,
					path + ".sequence",
					"Caller sequence duplicates the previous header."
				)
			elif header.sequence < previous:
				result.add(
					ValidationResult.CODE_OUT_OF_ORDER_SEQUENCE,
					source,
					path + ".sequence",
					"Caller sequence must be strictly increasing."
				)
		previous = header.sequence
		has_previous = true
	return result
