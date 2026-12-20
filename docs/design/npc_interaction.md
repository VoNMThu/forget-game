# NPC interaction and facing

## Approved behavior

An ordinary Player E interaction turns the NPC once toward the Player. Entering range does nothing. Standing and seated speakers keep their posture. At the end of the matching conversation the NPC restores the direction it held immediately before acceptance. Each attempt takes a fresh snapshot. A rejected dialogue start immediately releases the temporary turn. Interruption releases it only while that session still owns it. A newer explicit facing command, even in the same direction, takes precedence. Active scripted movement prevents restoration.

Cutscene dialogue never makes an automatic turn or restoration. Use explicit facing and movement actions. The scene chooses content. Facing history belongs only to the temporary interaction session. The class NPCController remains authoritative for direction. Neither progression flags nor input locks store facing state.

## Scene wiring

Use `InteractionPoint/Talk` on the NPC instance. Set its unique interaction_id, dialogue (the shared DialogueController) and data (DialogueData). For event-backed interactions also set coordinator, event_id and optionally flag. See `tests/npc_integration_checks.gd`. The scene may replace data between conversations. Missing content leaves the target unavailable. A false event predicate rejects the request before any turn. Apply ProgressionGate to Talk if the prompt should also be hidden.

The standard detector selects the nearest clear eligible point within 48 units. Only the NPC body is excluded as the target obstruction. The anchored point sits 5 px below the feet, just past the chair edge. Approach from the open side. PromptPoint follows visible height. Movement, disabled interaction, modal ownership and gate checks all apply independently. Returning to eligibility never simulates E.

## Manual F6 checks

Open `res://tests/npc_core_test.tscn`. Keep the existing fixed camera. Use R between cases. Check both the visible triangle and Output. The left NPC uses standalone dialogue. The right NPC uses a repeatable progression event that sets visited only on completion.

1. Press 3 twice after reset for UP. Stand just west of the left NPC at foot height. Before E the NPC remains UP. Press E and expect LEFT. Use Space to finish and expect UP. Press 3 once more for RIGHT, stand directly south and repeat for RIGHT → DOWN → RIGHT. Repeat with 1 toggling free sitting. Talk to the right NPC between attempts. Check that only the speaker turns.
2. Try E out of range, across the desk or while 5 moves the actor. No rejected contact may turn it. Press J then E at the left NPC for an invalid dialogue. Check immediate restoration without input loss. During ordinary dialogue U sends an unrelated test notification. The NPC stays turned until the real finish. O explicitly reissues the current facing. The new direction must survive dismissal.
3. During E dialogue press I. Check interruption and the previous facing in Output. The subsequent cutscene turns the left NPC RIGHT and starts its own dialogue. After Space it must remain RIGHT. Repeat I during the right NPC conversation and check event failure without a successful completion. Hold Tab and tap E or Space through transitions. Verify no bag flash, duplicate action or leaked movement. Open the bag separately and verify E cannot start world dialogue.
4. T seats the left actor while dialogue plays. Dismiss with Space. Try E from below the chair. Move clear and use Y to stand, follow North → East → South, face RIGHT and talk. Repeat with Player occupying the old StandPoint (480, 360). Expect one failed cutscene, seated posture and no remaining movement.
5. P runs movement plus dialogue. Finish text before arrival, then repeat waiting until after arrival. Both actions must finish before cleanup. Press 2 before P to include the second actor. G rejects conflicting movement and facing. H rejects a missing actor. F moves into the chair during dialogue. Leave text open until timeout and check one failure, zero velocity and released UI.
6. Retry T after moving away from StandPoint for a rejected alignment. Reload during playback. Test prior controls from [NPC movement](../technical/npc_movement.md). Follow the [regression checklist](../technical/progression_system.md), especially dialogue_test, cutscene_test, inventory_integration_test and progression_gameplay_test. Verify Player movement, choices, modal handoffs, cleanup, held input and event history.

The harness uses generic data only. Scene 001 remains outside this integration.
