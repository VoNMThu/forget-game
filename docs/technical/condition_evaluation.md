# Condition evaluation

ConditionEvaluator is a RefCounted helper. It does not need a scene node, autoload or update loop. Pass an initialized [SceneProgressionState](scene_progression_core.md) to each call. The evaluator only queries that instance. There is no event dispatch or gameplay integration.

## Authoring

In Godot create a ConditionData resource in the FileSystem dock. Set condition_type (Type enum, default ALWAYS), then fill the relevant exported fields. state_id and flag_id are StringName values defaulting to empty. expected_flag_value is a bool defaulting to false. children is an Array[ConditionData] defaulting to empty. Create inline children or assign saved resources. Treat definitions and their children as read-only during playback.

| Type | Valid configuration | Evaluation |
| --- | --- | --- |
| ALWAYS | No children | True |
| STATE_IS | Declared state_id, no children | Active state equals the ID |
| FLAG_IS | Declared flag_id, no children | Current value equals expected_flag_value |
| AND | One or more children | All match |
| OR | One or more children | Any matches |
| NOT | Exactly one child | Invert that child's valid value |

IDs must be nonblank and match declarations exactly. Other scalar fields are ignored. An unknown flag is invalid even when comparing against false.

## API

- ConditionEvaluator.new().validate(condition: ConditionData, progression: SceneProgressionState) -> ConditionResult returns Status.VALID or Status.INVALID. VALID says nothing about the runtime truth value.
- evaluate(condition: ConditionData, progression: SceneProgressionState) -> ConditionResult performs fresh validation, then returns Status.TRUE, Status.FALSE or Status.INVALID.
- ConditionResult.status is the typed status. reason is a diagnostic for INVALID and empty otherwise. is_true() returns true only for Status.TRUE. Never use the result object or its enum ordinal as a boolean.

~~~gdscript
func matches(rule: ConditionData, state: SceneProgressionState) -> bool:
	var evaluator := ConditionEvaluator.new()
	evaluator.debug_logging = true
	return evaluator.evaluate(rule, state).is_true()
~~~

Each call checks the dependency and the tree before reading runtime values. Validation checks all siblings of each well-formed group, including branches that cannot affect the boolean result. A malformed node or excessive path stops descent on that branch. Errors identify zero-based paths such as root.children[1].children[0]. The evaluator tracks ancestors by resource identity, allowing reuse between siblings and rejecting cycles on the active path. MAX_DEPTH is 32 including the root, a conservative bound on recursive calls. Keep trees small. Shared subtrees are visited per occurrence, so the depth limit does not cap total work.

Only valid trees proceed to boolean evaluation. AND and OR can then short-circuit. No state, flag or condition results persist between calls. Invalid calls issue one combined warning in Godot Output. debug_logging defaults to false and enables a single summary per valid evaluation. Call on demand to avoid repeated logs.

## Verification

Open res://tests/progression_condition_test.tscn and press F6. The scene runs checks on startup without a UI. It reuses progression_core_data.tres, starts at start, then explicitly moves to north and sets visited to true. Only these two writes should emit signals. The tests tear down intentionally cyclic resources after checking them.

Expected summary for the supplied fixture is [ProgressionConditionTest] PASS | passed=53 failed=0. The 23 [ConditionEvaluator] INVALID warnings exercise rejection paths. Any script error, missing summary, [ProgressionConditionTest FAIL] line or different count needs investigation. Run tests/progression_core_test.tscn separately to check the existing foundation.
