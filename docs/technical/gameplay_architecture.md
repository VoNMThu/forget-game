# Gameplay architecture

Forget composes gameplay per scene. The scene root chooses what a specific object means, wires dependencies and decides the next action. The [progression system](progression_system.md) checks eligibility and records outcomes. Gameplay components perform actions. A scene can use interaction, inventory or presentation without progression.

~~~text
Scene root ── routes one request ──> SceneProgressionCoordinator
    │                                   │
    │                          ProgressionController ──> ConditionEvaluator
    │                                   │                        │
    │                            accepted token          SceneProgressionState
    │                                   │                        │
    └─ objects / pickup / use <── gameplay result ──> effect ──> signals
          ▲                                                      │
          └──────── extra eligibility check ── ProgressionGate <─┘
~~~

The diagram shows responsibility flow. The coordinator calls the controller, then dispatches the chosen presentation or returns an item commit callback. ProgressionController never starts gameplay. Instances belong to the scene tree. Exported node references and bound callables connect them locally.

## Responsibility and ownership

| Component | Owns and controls | Main interface and collaborators | Boundary |
|---|---|---|---|
| [NPCController](npc_system.md) | Posture, anchored alignment, feet and facing revision | `try_sit`, `try_stand`, `move_along`, `face_towards`, `posture_changed`, `facing_changed` | No Player input or story routing |
| ScriptedActorMovement | One route, velocity, progress and terminal outcome per actor | `start`, `tick`, `stop`, `busy` and `finished` with NPC or cutscene driver | No autonomous navigation |
| NPCInteraction | Temporary direction snapshot and per-run cleanup | Interactable, DialogueController and optional SceneProgressionCoordinator | No movement or input ownership |
| Player | Character velocity, movement permission and facing | `set_movement_enabled`, `is_movement_enabled`, `set_scripted_facing`, `ignore_held_horizontal_input` used by modal owners and scripted movement | Does not select events or camera policy |
| [CameraController](camera_system.md) | Fixed framing by default, explicit follow target and room limits | `focus_on`, `set_follow_target`, `set_room_bounds`, `get_camera_mode`, `get_follow_target` called by scene or cutscene | No automatic player tracking |
| [InteractionDetector](interaction_system.md) | World E, pending requests, reach, occlusion, target and prompt | `try_interact`, `get_current_target`, `query_target`, `set_interaction_enabled`, `is_interaction_enabled`, `target_changed` with player and targets | Does not choose item compatibility |
| Interactable | Local enabled state, approach points and additional eligibility | `can_interact`, `interact`, `meets_gate`, `set_interaction_enabled`, `interacted`, `availability_changed` | Physical collision belongs to separate bodies |
| [DialogueController](dialogue_system.md) | Text, choice, standalone locks and local reservation handoffs | `start_dialogue`, `is_dialogue_active`, `reserve_dialogue`, `reserve_inventory`, `reserve_for_cutscene`, `dialogue_started`, `choice_selected`, `dialogue_finished`, `dialogue_interrupted` | Scene interprets choices |
| [CutsceneController](cutscene_system.md) | Preparation, steps, movement jobs, cinematic UI, outer locks and cleanup | `start_cutscene`, `is_cutscene_active`, `cutscene_started`, `step_started`, `step_finished`, `cutscene_finished`, `cutscene_failed` with shared dialogue, camera and bindings | No progression writes |
| [InventoryComponent](inventory_system.md) | Ordered unique item collection | `add_item`, `remove_item`, `has_item`, `get_item`, `get_items`, `item_added`, `item_removed`, `inventory_changed` | No UI or acquisition history |
| [InventoryController](inventory_ui.md) | Bag and Inspect session, selection by ID, input, feedback suspension | `open_inventory`, `close_inventory`, `toggle_inventory`, `is_inspecting`, `get_selected_item`, `show_use_failure`, `selection_changed`, `use_requested`, `use_unavailable`, `inventory_closed` | Seven visible slots do not cap ownership |
| [ItemPickup and ItemGrantController](item_pickup.md) | Source retirement and guarded insertion respectively | `is_acquired`, `reserve_pickup`, `grant_item`, `grant_from_source`, `item_granted`, `feedback_failed` with inventory and dialogue | Removing an item does not reset the source |
| [ItemUseTarget and ItemUseController](item_use.md) | Target policy, one-time use, physics-time validation, consumption and feedback | `is_available`, `accepts`, `evaluate`, `reserve_use`, `commit_use`, `item_used`, `feedback_unavailable` with bag and detector | Scene listeners own puzzle consequences |
| SceneProgressionState | Runtime graph, current state and boolean flags | `initialize`, `transition_to`, `set_flag`, `apply_effect`, `state_changed`, `flag_changed` | Never edits definition resources |
| ConditionEvaluator | Read-only validation and predicate evaluation | `validate` and `evaluate` return ConditionResult for controller and gate | No actions or subscriptions |
| ProgressionController | Registration, one active token, status, failure and completion counts | `trigger_event`, `complete_event`, `fail_event`, `event_started`, `event_completed`, `event_failed` | Does not own input or presentation |
| ProgressionGate | Cached condition result for a target | `initialize` and `allows` observe state and flag changes | Cannot enable a disabled source or run an event |
| SceneProgressionCoordinator | Matching listeners, outcome validation, effect delivery and inconsistent-event retry guard | `request_dialogue`, `request_cutscene`, `reserve_pickup`, `reserve_use` with local controller and presenters | No automatic sequencing or input handling |
| Scene root | Object bindings, route choice, authored resources, scene effects and explicit next request | Connects `interacted`, `item_used` and lifecycle signals | Delegates eligibility, targeting, playback and ownership |

## Five different facts

After consuming the test key, `inventory.has_item(&"test_key")` is false. The historical `acquired` flag and the pickup's `is_acquired()` remain true. The former records a story fact, the latter prevents another grant from that source. Event status describes the latest attempt. A repeatable event can be FAILED while `has_event_completed` remains true because an earlier attempt succeeded. Query the completion count for history. No single value substitutes for all five.

## Input ownership

Priority is **Cutscene > Dialogue > Inventory including Inspect > normal gameplay**. Player and InteractionDetector enforce separate movement and interaction permissions. Each owner preserves the original values. The shared DialogueController coordinates reservations within this scene.

1. The bag reserves its close callback. A higher owner takes over through that callback without returning control to gameplay. Tab opening is deferred and checked again against modal state.
2. Standalone dialogue reserves its active state before taking the bag. Failure feedback can instead suspend the bag. Only a matching finish with retained ownership restores its panel.
3. Cutscene validates dependencies and reserves the director before presentation. It takes the prior flags, interrupts standalone dialogue, closes inventory and retains the outer lock through cleanup. Embedded dialogue cannot release this lock.
4. The final owner restores each original permission independently. A previously disabled detector must stay disabled. The coordinator never calls either setter. Use deferred chaining after lifecycle notifications and respect presentation reservations. Deferred dispatch alone does not reserve a future modal.

World interaction and contextual use share the nearest clear eligible point within the configured radius (default 48). The use controller checks the selected target's item policy after targeting. Rejection never redirects to a farther compatible target.

## Example from the test room

At B the detector sends E to Talk. Its scene router selects reveal or repeat once. The controller evaluates the event against the initialized state and reserves a token. The coordinator connects result listeners before starting dialogue. The last Space delivers the matching dialogue ID and choice. Successful effect application sets `revealed`. The pickup gate refreshes synchronously on `flag_changed`. The coordinator then completes the event. C still requires an eligible E interaction. No item is granted by the flag signal.

## Reuse

Instance the same component scenes with fresh nodes and shared read-only definitions. A new room initializes independent flags, pickup states, inventory and event records. Keep scene-specific routes small and explicit. There is no global story manager, persistence, rewind or parallel event scheduler. Introduce additional infrastructure only when a concrete scene needs it.
