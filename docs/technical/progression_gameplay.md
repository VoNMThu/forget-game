# Gameplay progression integration

Use one SceneProgressionCoordinator beside an initialized ProgressionController. Assign the same DialogueController and CutsceneController as the bag. Keep these references stable. The scene owns event definitions, alternative routes and deferred chaining. See tests/progression_gameplay_test.gd for a complete example.

## Contracts

- Call ProgressionGate.initialize(target, state, condition) once after state initialization. Use the pickup's Interactable child. One gate per target. Invalid conditions fail closed. Detector queries use the cache, state and flag signals refresh it, and E and contextual use recheck it. A removed gate leaves the guarded target unavailable. Target enablement, visibility, collision and pickup exhaustion remain independent.
- Connect one router to interacted. Choose one event per press. request_dialogue(event_id, data, flag, required_choice) and request_cutscene(event_id, data, destination) return start acceptance. Observe event_completed or event_failed for the terminal result. An empty choice accepts any completed dialogue. An unexpected choice fails the event. dialogue_interrupted identifies abnormal cancellation without changing dialogue_finished semantics.
- The coordinator owns resolution for its events. Do not resolve them externally or replay raw controller signals. Each listener binds the accepted token and checks the presentation ID. Existing presenters serialize operations and publish synchronous results without a separate playback ID. A fabricated same-ID signal on the current connection cannot be distinguished from a real result.
- Bind ItemPickup.reserve_pickup to coordinator.reserve_pickup.bind(source, item_id, event_id, flag). Bind ItemUseTarget.reserve_use to coordinator.reserve_use.bind(target_id, item_id, event_id, flag, destination). Keep target IDs unique. For alternatives route by item ID in a scene callable. An unset hook preserves ordinary operation. A configured hook must synchronously return a valid Callable accepting a success boolean, or an empty Callable to reject.
- Acquisition resolves on return from grant_from_source after insertion and source retirement. Optional feedback start failure still counts as acquisition. The flag records history, never current ownership. Direct grants outside this pickup route do not set it.
- Use resolves after commit_use, the configured consumption policy, bag closure and synchronous item_used listeners. Only the original operation holds its completion callback. A downstream asynchronous puzzle effect needs a separate scene-specific acknowledgement. Do not treat feedback as that acknowledgement.
- can_apply_effect and apply_effect handle one optional flag and one optional transition. Empty IDs omit that effect. The coordinator sets flags true. Both values commit before flag then state notifications. Avoid concurrent state writers. If gameplay succeeded but progression failed, inspect Output and reconcile scene data manually. The coordinator blocks that event for its lifetime. Failure does not undo gameplay.
- Start a follow-up with call_deferred from the matching event_completed handler. Wait for optional presentation feedback first when required. The test door intentionally has no success feedback. The coordinator never changes player input flags.

## F6 checklist

Open tests/progression_gameplay_test.tscn with all test switches off. Watch Output and Debugger. Two probe failures are expected for an unknown flag and invalid dialogue. Unrelated and stale test callbacks should be ignored.

1. Hold Tab during A. Check opening until the bars leave, then exploration. Release and press Tab again. Walk to C before B and check that E cannot collect.
2. At B press E. Check revealed stays false until the last Space. Repeat B twice. Only repeat counts increase. Test holding Tab across dialogue completion.
3. At C collect once. Check acquired, pickup dialogue and duplicate rejection. With the bag open away from D use Space. Check failure feedback, unchanged selection, ownership and exploration. Try again from Inspect.
4. At D use E, then Tab, E and Space. Check one consumption, acquired still true, unlocked and closing together, then completed only after the second cutscene. Press E for the changed description. Return to C and check no reacquisition.
5. Restart separately with each root switch enabled. Fail Opening removes the camera during playback and must leave opening. Interrupt First Dialogue aborts B without revealing C, then permits a fresh B. Remove Coordinator During Dialogue must fail B and leave the dialogue's own input lock intact until dismissal. Restart after destructive test cases. Stop F6 during each modal and check for teardown errors.
6. Re-run the existing inventory integration scene for reusable items, selection, feedback, blocked targets and handoffs. Re-run prior progression tests. No runtime pass is implied by this checklist.
