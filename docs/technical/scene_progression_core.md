# Scene Progression Core

Each scene that needs progression can own a `SceneProgressionState` instance. The component starts uninitialized. Its owner calls `initialize(data)` once with an Inspector-authored `SceneProgressionData` Resource. The core stores one current state and a local table of boolean flags. There is no production scene integration.

## Resource schema

| Resource | Inspector fields |
| --- | --- |
| `SceneProgressionData` | `scene_id: StringName`, `state_ids: Array[StringName]`, `initial_state_id: StringName`, `transitions: Array[SceneStateTransition]`, `flags: Array[SceneFlagDefinition]` |
| `SceneStateTransition` | `from_state: StringName`, `to_state: StringName` |
| `SceneFlagDefinition` | `flag_id: StringName`, `default_value: bool` (false by default) |

IDs are exact, case-sensitive keys. Blank and whitespace-only IDs are invalid. State IDs and flag IDs must be unique within their respective lists. The initial state and both endpoints of every directed edge must be declared. Duplicate edges, self-edges, and missing entries are invalid. States without outgoing edges are valid terminal states. The graph can branch, converge, or cycle through distinct states.

`get_validation_error()` returns the first configuration issue or an empty string. Initialization validates the entire configuration before adopting any values. Runtime instances copy the graph and defaults, so sharing the same Resource gives each instance independent runtime data. Treat the authored Resource and its children as read-only while running the scene.

## Runtime API

| Method | Result |
| --- | --- |
| `initialize(data) -> bool` | Initializes on valid data. A failed attempt can be retried. An active instance rejects reinitialization. |
| `is_initialized() -> bool` | Reports whether initialization succeeded. |
| `get_current_state() -> StringName` | Returns the current state, or an empty ID before initialization. |
| `has_state(state_id)`, `is_state(state_id) -> bool` | Tests declaration and active state respectively. |
| `can_transition_to(state_id) -> bool` | Tests the graph from the current state. |
| `transition_to(state_id) -> bool` | Applies an explicitly allowed edge and emits `state_changed(previous_state, current_state)`. |
| `has_flag(flag_id) -> bool` | Checks whether a flag is declared. Call this before using its value in a logical condition. |
| `get_flag(flag_id) -> bool` | Returns the stored value. An unknown flag logs an error and returns false, which is also a valid flag value. |
| `set_flag(flag_id, value) -> bool` | Updates a declared flag and emits `flag_changed(flag_id, previous_value, current_value)`. An unchanged value succeeds without a signal. |
| `get_flags() -> Dictionary[StringName, bool]` | Returns an independent copy of the current flags, or an empty dictionary before initialization. |

Signals emit synchronously after the new value has been stored. Callbacks can read the committed data. Any further change during a notification is rejected, including changes to other flags or state. An unchanged write is still a no-op. A graph query can report that an edge exists during a callback even though execution must wait until notification returns.

Enable **Debug Logging** on an instance to log successful initialization, mutations, and expected transition rejections in Godot Output. Invalid configuration and programming errors are reported even with debug logging off.

## Manual verification

Open `res://tests/progression_core_test.tscn` in Godot and press **F6**. The test runs on scene startup. It intentionally exercises invalid operations, so diagnostics prefixed with `[SceneProgression:...]` are expected. Check that the final `[ProgressionCoreTest]` summary displays `PASS` and `failed=0`, with no `[ProgressionCoreTest FAIL]` lines. The scene has no UI.

The core keeps no history and does not implement conditions, event execution, cross-scene state, save/load, or rewind.
