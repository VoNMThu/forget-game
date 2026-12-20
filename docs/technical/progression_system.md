# Scene-local progression system

Read [gameplay architecture](gameplay_architecture.md) for ownership across systems. Progression answers whether a scene event may start and records how it ended. The scene chooses a route. The coordinator applies effects only after the required gameplay outcome.

## Files and definitions

Paths are relative to `res://`. All ID fields use StringName. Treat authored Resources as immutable.

| Under scripts/resources/ | Definition |
|---|---|
| `scene_progression_data.gd` | SceneProgressionData contains scene_id, state_ids, initial_state_id, transitions and flags. `get_validation_error()` returns an empty string on success. |
| `scene_state_transition.gd` | SceneStateTransition contains from_state and to_state, a single directed edge. |
| `scene_flag_definition.gd` | SceneFlagDefinition contains flag_id and default_value (false by default). |
| `condition_data.gd` | ConditionData contains condition_type, state_id, flag_id, expected_flag_value and children (Array of ConditionData). |
| `progression_event_data.gd` | ProgressionEventData contains event_id, condition and repeatable (false by default). |
| `condition_result.gd` | Runtime RefCounted result with status, reason and `is_true()`. |

`scripts/components/` holds `scene_progression_state.gd`, `progression_controller.gd`, `progression_gate.gd` and `scene_progression_coordinator.gd`. Each has a matching .tscn under `scenes/components/`. `scripts/components/condition_evaluator.gd` is a RefCounted helper. See `data/progression/test/progression_core_data.tres` for a shared graph. The integration room builds its own generic definitions in `tests/progression_gameplay_test.gd`.

## Configure a room

1. Instance SceneProgressionState as State and ProgressionController as Events. Set Events.progression to State. Create a SceneProgressionData with a unique local graph, for example opening → exploration → closing → completed. Declare revealed, acquired and unlocked as false. Each direction needs its own edge.
2. Create event definitions in Events.events. Set reveal to STATE_IS exploration, collect to FLAG_IS revealed true, unlock to FLAG_IS acquired true and close to STATE_IS closing. Use a separate repeatable event for revisiting a revealed clue. Add the opening event with STATE_IS opening.
3. Instance SceneProgressionCoordinator as Coordinator. Assign controller, dialogue and cutscene. Share dialogue and cutscene with the bag and grants. Leave CutsceneController.automatic empty when the coordinator starts the opening.
4. Instance ProgressionGate as PickupGate. Assign the scene script's configuration and dialogue exports. Initialize once after child nodes are in the tree. Stop on setup failure. The following excerpt wires only the reveal route.

~~~gdscript
extends Node2D

@export var config: SceneProgressionData
@export var reveal_text: DialogueData
@export var pickup_condition: ConditionData

func _ready() -> void:
	if not $State.initialize(config) or not $Events.initialize():
		return
	if not $PickupGate.initialize($Key/Interactable, $State, pickup_condition):
		return
	$Talk.interacted.connect(_talk)

func _talk(_actor: Node2D) -> void:
	$Coordinator.request_dialogue(&"reveal", reveal_text, &"revealed")
~~~

5. Use FLAG_IS revealed true for pickup_condition. Bind the pickup and use hooks before allowing input. For a complete example see the [integration contract](progression_gameplay.md). Start the opening after setup. Connect event_completed to a scene handler and defer close only for a successful unlock. Each new request evaluates its conditions again.
6. Use a fresh scene instance on reload. Each state copies its graph and flags. Each controller owns its own records and retains condition references. Keep definitions and node wiring stable. `get_progression_state()` returns the registered state used for both validation and effects, or null when unavailable.

## State and predicates

[SceneProgressionState](scene_progression_core.md) rejects missing data, blank or duplicate IDs, unknown endpoints, self edges, duplicate edges and invalid initial states. Fix rejected data and retry `initialize(data)`. Successful initialization cannot be repeated on that instance. Query `is_initialized`, `get_current_state`, `has_state`, `is_state` and `can_transition_to`. Only `transition_to` along an allowed edge changes state. Check `has_flag` before `get_flag`. `get_flags` returns a copy. `set_flag` cannot create a flag. Assigning its current value succeeds silently.

Signals are `state_changed(previous_state, current_state)` and `flag_changed(flag_id, previous_value, current_value)`. Change callbacks cannot nest mutations. `can_apply_effect(flag, destination)` preflights a pair. `apply_effect(flag, value, destination)` validates again and commits both values before notifying flag then state listeners. Empty IDs omit their respective effect. The coordinator sets flags true. This narrow atomic operation covers progression only.

[ConditionEvaluator](condition_evaluation.md) uses `validate(condition, progression)` for VALID or INVALID and `evaluate(condition, progression)` for TRUE, FALSE or INVALID. Only TRUE permits gameplay. ALWAYS, STATE_IS and FLAG_IS are leaves. AND and OR require at least one child. NOT requires exactly one. Example `AND(STATE_IS(exploration), NOT(FLAG_IS(acquired, true)))`. Full validation precedes short-circuit evaluation. Unknown references, missing children, cycles, invalid kinds and paths deeper than 32 levels (root at one) invalidate the tree, including hidden branches. Siblings may share a child. No evaluation mutates state.

## Event execution

[ProgressionController](progression_events.md) registers all definitions together with `initialize()` after state setup. Missing, duplicate or blank event IDs and invalid conditions reject registration. A currently false predicate is valid. Use `is_initialized`, `has_event` and `can_trigger_event` for queries. No query reserves a token.

- `trigger_event(event_id)` returns zero for rejection. Acceptance reserves one positive controller-local token before `event_started(event_id, execution_token)`. Only one event can run. Use `is_event_running` and `get_active_event_id`.
- `complete_event(token)` or `fail_event(token, reason)` accepts only the matching active token once. A response inside event_started is held until all start listeners have observed RUNNING. It can finish before trigger_event returns. Terminal notifications clear the active slot before `event_completed(event_id, execution_token)` or `event_failed(event_id, execution_token, reason)`. Triggering inside lifecycle notifications is rejected. Defer an explicit follow-up. Never resolve a coordinator-owned token from another handler.
- `get_event_status` returns INVALID for unknown events, otherwise IDLE, RUNNING, COMPLETED or FAILED. `get_last_failure_reason` describes failure. `get_event_completion_count` and `has_event_completed` retain successful history. Failure alone does not exhaust a one-shot. Repeatable events recheck eligibility on every attempt. Disposal clears records and rejects late responses.

## Gameplay boundaries and recovery

`ProgressionGate.initialize(target, source, condition)` installs one additional eligibility check. `allows(false)` reads the cached result. `allows()` refreshes it. State and flag signals update the cache. E and actual use recheck eligibility. FALSE, INVALID and missing dependencies deny access. An open gate cannot reset source exhaustion, enable unrelated locks, change collision or grant an item.

| Coordinator call | Success boundary |
|---|---|
| `request_dialogue(id, data, flag, choice, starter)` | Optional flag and choice default empty. The optional starter defaults to ordinary playback. NPCInteraction uses it to revalidate the target after reservation and attach per-run cleanup. Matching dialogue_finished with required choice. A rejected start, interruption or wrong choice fails. |
| `request_cutscene(id, data, destination)` | Matching cutscene_finished after cleanup. Rejection or cutscene_failed does not advance state. |
| `reserve_pickup(source, expected_source, item_id, id, flag)` | Returns a bound receipt to ItemPickup. Successful grant and source retirement count even if optional feedback cannot start. Direct grants outside this route do not set history. |
| `reserve_use(target, item, target_id, item_id, id, flag, destination)` | Optional destination defaults empty. After successful target commit, configured consumption, bag closure and synchronous item_used handlers. Wrong item or target never authorizes the effect. |

Presentation return values indicate start acceptance. Completion uses ID and bound token. Owned listeners disconnect at termination or teardown. No player dialogue timeout exists. Controllers do not provide unique playback IDs for fabricated same-ID signals. Asynchronous puzzle consequences need explicit scene acknowledgement. Feedback presentation is separate from committing an item.

A competing state write can invalidate a previously valid transition. If gameplay already succeeded, the coordinator reports the inconsistency, fails the execution when possible and blocks that ID locally. Inspect inventory, source, target and flags before recovery. No automatic retry, rollback or persistence exists. Do not bypass the guard by triggering directly.

## Manual verification

Use a debug run. Enable `debug_logging` on the state, controller, coordinator or gate as needed. ConditionEvaluator has a separate debug_logging property. Inspect Output and Debugger. These are expected results, not recorded passes.

### Progression F6

Run each scene under `res://tests/` separately.

| Scene | Expected checks |
|---|---|
| `progression_core_test.tscn` | Initialization, graph and flag rejection, signal counts, copies, unchanged definitions and isolated instances. Intentional rejection errors are announced. |
| `progression_condition_test.tscn` | Nested logic, invalid siblings, direct and indirect cycles, depth, read-only behavior. Expect INVALID warnings. |
| `progression_event_test.tscn` | Registration, concurrent requests, reentrancy, stale tokens, duplicate resolution, history, registered state identity and teardown. Invalid registration warnings are intentional. |
| `progression_gameplay_test.tscn` | Run the [A–D steps and failure switches](progression_gameplay.md). Real cutscenes, dialogue, pickup, inventory and use drive successful results. |

Require PASS and failed=0 for the first three. For gameplay require the A–D completion message, no assertion failures and correct input behavior. Run one root switch at a time. Reset switches before the normal run.

- **Conflict After Use** forces another state writer during the real item_used signal. Expect a deliberate coordinator inconsistency error, FAILED unlock, closing without a closing movie, consumed key, acquired true and unlocked false. Require the conflict containment message. Restart afterward.
- **Reload On Completion** reloads this scene after successful D. Verify opening repeats with empty inventory, fresh source, available door, default flags and zero prior completions. Play twice.
- With switches off, rapidly alternate E, Space and Tab near B and D. Hold Tab through opening preparation and closing cleanup. Verify no bag flash, carry-over press, duplicate action or stuck input. Release and press again. Try Space away from D in both panels. Failure preserves selection and item, success closes the bag. Stop during playback and during dialogue. Check for unexpected errors.

See the [seated NPC sequence](npc_system.md) for a real greeting event followed by a deferred cutscene event, including blocked standing and failed completion.

### Gameplay regression F6

| Scene path | Manual check |
|---|---|
| `res://scenes/levels/prototype_room.tscn` | WASD and arrows, diagonal movement, release to idle and wall collision |
| `res://scenes/levels/classroom.tscn` | Move by desks and shelves. Check physical blocking, nearest clear E prompt and range loss. Enable debug_log_interactions for Output. |
| `res://tests/camera_test.tscn` | Fixed Camera stays fixed. Follow Player tracks only after explicit selection. Switch back. |
| `res://tests/dialogue_test.tscn` | E at both targets, reveal and advance with separate Space presses, choose with arrows, verify choice ID and movement return |
| `res://tests/cutscene_test.tscn` | Run A–E, check unskippable steps, bars and dialogue. At E wait past movement, then dismiss with Space before the next presentation. |
| `res://tests/inventory_core_test.tscn` | Check rejection, ordering, removal and bulk ownership diagnostics |
| `res://tests/inventory_ui_test.tscn` | Load ten with 1, navigate beyond seven slots. Use 7 and 8 independently to disable permissions before Tab and verify exact restoration. |
| `res://tests/item_pickup_test.tscn` | Pick up, remove with 3 and revisit. Try 5 before pickup for a cutscene conflict and 7 for feedback validation. |
| `res://tests/inventory_use_test.tscn` | E toggles Inspect, A/D and arrows browse, W/S scroll. Test Space on reusable, rejected, blocked and consumable targets. Verify post-use E. |
| `res://tests/inventory_integration_test.tscn` | Try 5 and 6 with bag open, 7 and 8 for synchronous handoffs, 9 and 0 for independent locks. Hold Tab during transitions. Confirm original flags survive and use R to restart. |

### Project F5

The configured main UID resolves to `res://main.tscn`. Expect `Forget: Project initialized successfully.` and no unexpected startup errors. Main currently has no gameplay room. F5 checks startup only. Record engine version, scenario, expected and actual output, and any unexpected diagnostics before accepting the milestone.
