# Progression events

## Scene setup

Instance scenes/components/progression_controller.tscn. Assign progression to the local [SceneProgressionState](scene_progression_core.md). Initialize that state with SceneProgressionData before calling initialize() on the controller.

In FileSystem create ProgressionEventData resources. Set a unique nonblank event_id (StringName), an explicit [ConditionData](condition_evaluation.md) condition and repeatable (bool, default false). Choose ALWAYS for an unconditional request. Add the resources to the controller's exported events array. Keep definitions, child resources and dependencies stable during playback.

Registration adopts a temporary dictionary only after all definitions validate. A valid but currently false condition can register. Missing or uninitialized state, null entries, blank or duplicate IDs and malformed conditions reject initialization. A failed first attempt can be corrected and retried. Reinitialization after success is rejected. Each instance owns separate records even with shared definitions.

## API

IDs are StringName and tokens are int. Status values belong to ProgressionController.Status.

| Method | Contract |
| --- | --- |
| initialize() -> bool | Register exported definitions |
| is_initialized() -> bool | Whether registration succeeded and records are retained |
| has_event(event_id) -> bool | Exact ID lookup |
| can_trigger_event(event_id) -> bool | Read-only eligibility query, no reservation |
| trigger_event(event_id) -> int | Recheck eligibility and return a positive token or 0 on rejection |
| complete_event(execution_token) -> bool | Accept one matching success |
| fail_event(execution_token, reason: String) -> bool | Accept one matching failure |
| is_event_running() -> bool | Whether a token is active |
| get_active_event_id() -> StringName | Empty when idle |
| get_event_status(event_id) -> Status | IDLE, RUNNING, COMPLETED, FAILED or INVALID |
| has_event_completed(event_id) -> bool | At least one historical success |
| get_event_completion_count(event_id) -> int | Number of successful executions |
| get_last_failure_reason(event_id) -> String | Latest FAILED reason, cleared on next accepted start |

Before initialization and for unknown IDs, queries return false, 0, INVALID or an empty string as appropriate. Mutable records are private.

## Lifecycle

Eligibility requires an available controller, a registered ID, no active event or notification, remaining one-shot eligibility, a live progression dependency and a fresh TRUE result. FALSE and INVALID both reject. Query results can expire. Rejection leaves records unchanged and emits no lifecycle signal.

1. Reserve a monotonically increasing token, mark RUNNING and emit event_started(event_id, execution_token). Tokens are unique within one controller lifetime. Keep the issuing controller with the token.
2. Only the first matching resolution is accepted. During event_started the outcome is reserved immediately. All start listeners observe RUNNING. Commit follows the final listener, before trigger_event returns its original token. Otherwise resolution commits immediately.
3. Success increments the count. Failure records a reason and preserves previous successes. Both release the active execution before event_completed(event_id, execution_token) or event_failed(event_id, execution_token, reason). Conditions are not checked at resolution. A failed one-shot with zero successes can retry. A repeatable event can be FAILED with a positive count.
4. All lifecycle callbacks reject nested starts. Terminal callbacks cannot resolve again. Further requests must be explicit after notification returns. No queue, automatic retry, polling, chaining, timeout or rollback exists.

External executors own gameplay effects. The controller does not change flags or state. Losing the progression dependency blocks new starts but does not invalidate a matching token. Tree exit ends the controller lifetime. Unresolved work is abandoned without artificial completion. Already accepted synchronous responses are delivered before clearing records. Use queue_free() for destruction during callbacks and check validity before late calls.

## Verification

debug_logging defaults to false. Enable it for registration, tokens, results and rejection reasons. Configuration and condition warnings remain visible independently.

Run tests/progression_event_test.tscn with F6. The scene has no UI. It reuses progression_core_data.tres plus once, repeat and gated definitions. Only test listeners simulate execution. A disposable in-memory condition is deliberately corrupted to check INVALID after registration. The test never edits the shared fixtures.

Expect [ProgressionEventTest] PASS | passed=99 failed=0 and no [ProgressionEventTest FAIL] or script errors. Initialization and condition warnings are intentional for rejection tests. Run progression_core_test.tscn and progression_condition_test.tscn separately for regression coverage.
