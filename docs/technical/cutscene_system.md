# Scene-local cutscenes

## Setup and ownership

1. Instance scenes/components/cutscene_controller.tscn beside a configured DialogueController and CameraController. Assign Dialogue and Camera. The director uses the same Player and InteractionDetector references as Dialogue. Use one controller per scene.
2. In Bindings add StringName keys with NodePath values relative to the controller, e.g. player → ../Player, exit → ../ExitMarker. Bind actors to CharacterBody2D, route points to Marker2D, visuals to CanvasItem and focus targets to Node2D. Use gameplay visuals, keeping the controllers and their UI private. Keep dependencies ready and bindings stable throughout a run.
3. In FileSystem create a CutsceneData resource. Save as .tres. Enter a stable cutscene_id (StringName), expand steps (Array[CutsceneStep]) and create a CutsceneStep per entry. Choose execution_mode, then populate actions (Array[CutsceneAction]) with new resources. Choose kind and set the fields below. Unused fields can retain defaults. Do not edit shared resources during playback.
4. Leave Automatic empty for event-only activation. Assign a CutsceneData for deferred startup after scene readiness. For an event, connect Interactable.interacted to a scene method like the following.

~~~gdscript
@export var sequence: CutsceneData

func _on_interacted(_actor: Node2D) -> void:
	if not $CutsceneController.start_cutscene(sequence):
		push_warning($CutsceneController.last_error)
~~~

## Controller API

start_cutscene(data: CutsceneData) -> bool validates all steps and resolved references before taking control. False indicates a rejected request, including overlapping cutscenes, dialogue cleanup or invalid configuration. Read last_error immediately. Rejection sends no lifecycle signals. is_cutscene_active() -> bool includes entry and exit.

Accepted runs emit cutscene_started(cutscene_id), step_started(step_index) and step_finished(step_index) with zero-based indices. Exactly one terminal signal follows cleanup, either cutscene_finished(cutscene_id) or cutscene_failed(cutscene_id, reason). IDs are StringName, indices int and reasons String. A terminal listener may start another run if dependencies remain available.

## Execution and actions

Sequential steps launch one job at a time. Parallel steps launch the full batch in one physics tick before polling for completion. All jobs must finish. Successors begin on a subsequent physics tick. A parallel batch allows one action per actor (movement or facing), one per visual, one camera command, one fade and one presentation command (dialogue, show or hide text). Aliases resolve to node identity. Independent waits and movement by different actors may overlap. Durations are finite nonnegative seconds.

| Kind | Fields and completion |
| --- | --- |
| WAIT | duration in physics time |
| DIALOGUE | dialogue (DialogueData). Waits for the reserved controller's matching dialogue_finished. Observe choices on DialogueController.choice_selected. |
| MOVE_ACTOR | target_id, ordered waypoint_ids then destination_id. Ends at the last marker or fails on stalled progress. |
| FACE_DIRECTION | target_id, facing (DOWN, LEFT, UP, RIGHT). Immediate. |
| SIT_ACTOR | target_id identifies an NPCController. seat_id resolves the local desk root containing Chair, SeatPoint and StandPoint. Start at StandPoint. |
| STAND_ACTOR | target_id identifies a previously anchored NPC. Uses the stored desk and checks the standing path again. |
| FADE_IN / FADE_OUT | Interpolate current black opacity to 0 or 1 over duration. Zero duration applies immediately. An opening FADE_IN initializes opaque before entry. |
| SHOW_TEXT | text, immediately displayed with multiline wrapping. A fresh Space hides it and completes the job. |
| HIDE_TEXT | Immediately clear the screen and waiting state. |
| SHOW_NODE / HIDE_NODE | Set the target_id visual's local visibility immediately. Physics remains independent. |
| CAMERA_FOCUS | Call focus_on with target_id's world position, entering FIXED. |
| CAMERA_FIXED | Call focus_on at the current camera position. |
| CAMERA_FOLLOW | Call set_follow_target with target_id. Use only for approved scenes. |

Camera commands complete on acceptance. Add WAIT for framing time if desired. Existing smoothing, limits and missing-target fallback remain with CameraController. Losing a required node fails the current run. FIXED remains the production default.

## Movement and input

ScriptedActorMovement owns per-job waypoint progress. Each physics tick caps speed at the remaining distance divided by delta and uses move_and_slide. Defaults are 80 px/s, 2 px tolerance and 2 s blocked_timeout without meaningful progress. All three must be finite and positive. No snapping or pathfinding. Place reachable markers with clearance for the actor's collision shape. Use floating CharacterBody2D actors with set_scripted_facing(direction: Vector2) and suspend autonomous motion beforehand. The test actor reuses the Player script with normal input disabled. The real Player remains input-locked throughout.

Automatic startup marks the controller busy before deferring readiness checks. After validation, start_cutscene synchronously calls reserve_for_cutscene(director) before any presentation. It takes the original movement and interaction flags, including those inherited from inventory or standalone dialogue. begin_cutscene(director, inset) interrupts standalone dialogue or closes inventory while the reservation is held. CLEANUP blocks inventory until presentation, any nested dialogue and both flags have been restored. A preempted dialogue sends no completion or choice event. Normal start_dialogue(data) remains available outside cutscenes. The director supplies itself as the optional second argument inside its reservation. Nested dialogue restores the locked flags. Its normal keyboard controls apply, including choices. Only CutsceneUI consumes Space for fullscreen text, ignoring echoes. The physics scheduler opens each subsequent prompt on a later tick. There is no skip or Escape cancellation.

## Presentation and cleanup

CutsceneUI uses layer 30 above DialogueUI (20). Draw order is bars, fade, then black text screen. Edit bar_height (80 px), bar_color (#05070C), enter_duration and exit_duration (0.3 s each) in Inspector. Smoothstep animates the bars. The dialogue stack moves up by the bar height during the reservation. Camera zoom and viewport dimensions are unchanged.

Removing a required binding or controller, blocked movement or interrupted dialogue ends the run. Cleanup disconnects lifecycle listeners, stops owned movement, clears jobs, releases owned dialogue, restores the layout, fade opacity and prior input flags, and hides temporary presentation. Failure bypasses the exit animation. A generation counter guards signal re-entry. No action timers or tweens outlive playback. Actor positions, visibility and camera commands persist. Explicitly restore them in the sequence when needed.

## Manual verification

Open tests/cutscene_test.tscn and press F6. Approach each solid station from below and press E. Watch Output. During every run try WASD, arrows, E and Escape, then verify normal movement and interaction after cleanup. Repeat each station.

- A starts opaque, fades in, waits, plays the Vietnamese paper prompt with choices above the bottom bar, walks Player through two markers and faces right.
- B first routes the pink actor to the left. Finish dialogue quickly while it moves around the central wall. Input must stay locked until arrival. Repeat and delay dialogue until after arrival to test the opposite order.
- C fades out. Hold Space on the first caption. The second waits for a separate press. Check the pink memory diamond during fade-in and its removal.
- D focuses left, follows the moving actor, freezes and refocuses the original center.
- E positions the actor on the left, then pairs each leg of the walk with one line. Wait for the actor to stop. The line and input lock must remain until Space. Confirm An's line to start the return trip with Minh's line. Confirm the second line to finish. If confirmed early, movement still has to finish before the next step.
- For the original failure test, temporarily assign data/cutscenes/test/e_blocked.tres to element 4 of Examples on the test root. Trigger E and leave dialogue open. Expect one failure after two seconds without progress, restored opacity and no leftover dialogue. Restore e_dialogue.tres after testing.
- F assigns data/cutscenes/test/f_auto.tres to CutsceneController → Automatic in Inspector. Run F6, advance with Space and try the stations again. Clear Automatic after testing.

For negative checks use a scratch copy. Duplicate a movement in B's parallel step, remove a referenced binding or set a negative duration. Each should reject before locking. Call start_cutscene twice in the same event and verify only the first starts. Try during unrelated dialogue. Disable either input flag before an automatic run and check its getter afterwards. Remove a required marker during playback and verify a single failure. Run tests/dialogue_test.tscn separately to check normal margins, and check classroom collisions and camera.

No nested groups, branching, persistent state, player cancellation, navigation, audio or production story content. Use short captions that fit the viewport. Automatic startup assumes dependencies exist when deferred startup runs. Dynamically loaded scenes should call the event API once ready.

## NPC actions

SIT_ACTOR and STAND_ACTOR append values 13 and 14. Earlier serialized values are unchanged. Bind IDs to NodePaths relative to the director. Validation projects posture in authored order, so STAND_ACTOR can precede MOVE_ACTOR. The same actor cannot own two posture, facing or movement actions in a parallel batch, even under aliases. Dialogue and movement use separate channels. A batch waits for every job.

Only the NPC's [validated transfers](npc_movement.md) change seating. A free sitting placeholder has no desk anchor. STAND_ACTOR on that placeholder fails at execution. Collision and occupancy are rechecked during playback. Failure closes the cutscene, stops its own jobs and interrupts its presentation. Earlier actions are not rolled back. Use [the NPC test room](../design/npc_interaction.md) to verify these cases. The [seated sequence](npc_system.md) exercises a sequential stand followed by a parallel move and dialogue under a progression token. Explicit cutscene facing persists after the dialogue closes.
