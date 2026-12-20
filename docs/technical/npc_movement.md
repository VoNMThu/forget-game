# Scripted NPC movement

The existing ScriptedActorMovement is a single-use RefCounted job. NPCController.move_along(points) accepts an Array[Marker2D] in traversal order, including the destination. Use one element for a direct trip. The returned job immediately exposes outcome and failure. REJECTED requests emit nothing and never stop another job. For RUNNING jobs connect finished(outcome, reason) synchronously. COMPLETED, FAILED and CANCELLED are terminal. Call stop() on the original handle to cancel. Never tick a handle owned by an NPC or cutscene.

~~~gdscript
var points: Array[Marker2D] = [$Corner, $Destination]
var job := $Actor.move_along(points) as ScriptedActorMovement
if job.outcome == ScriptedActorMovement.Outcome.RUNNING:
	job.finished.connect(_on_trip_finished, CONNECT_ONE_SHOT)
else:
	print(job.failure)
~~~

A standalone NPC schedules tick(delta) only while driving its job. MOVE_ACTOR uses the existing cutscene physics loop instead. Both call start(action) after assigning actor and route. This replaces the previous internal tick(action, delta) contract. An actor-local metadata entry belongs to the accepted job until it releases velocity, listeners and ownership before notification. Do not edit this entry. Cutscene checks at binding and launch. A conflicting launch fails that cutscene without cancelling the existing job. Player input must be disabled for scripted movement.

Assign an optional CutsceneAction to movement_settings for standalone trips. Only speed, tolerance and blocked_timeout are read. Defaults are 80 px/s, 2 px and 2 s. Cutscene jobs use their action settings. The route list and settings are copied at acceptance. Marker positions remain world-space references. Removing any required marker fails the trip. Use stationary, reachable points in the same world with clearance for the 10 px foot radius. Distance improvement resets the stall timer. A sliding contact alone is insufficient to fail. No automatic retry or pathfinding occurs.

## Seating contract

Call try_sit(desk) or try_stand() in a physics tick. Both return bool. First walk to within 2 px of StandPoint while standing. The current unrotated StudentDesk has SeatPoint at Chair origin, exactly 72 px east of StandPoint. Only this local alignment is supported. The physical root, visual, interaction and prompt markers move together. Leaving an invisible body at StandPoint would block the aisle and sort the sprite at the wrong location.

A shape query tests the initial position, sweeps the foot circle and checks the destination. Only the actor and the associated chair are excluded from the transfer sweep. The chair is included at the standing destination. The seated body deliberately shares the chair footprint while stationary. Both colliders stay enabled for everyone else. Blocked transfers leave both position and posture unchanged. A seated actor must leave the chair explicitly. Ordinary unanchored posture changes remain in place. Do not move or remove occupied furniture. Missing furniture prevents standing and requires scene recovery. No animated transfer is provided.

## F6 in res://tests/npc_core_test.tscn

Use R between independent cases. Check Output and Debugger. The initial cancellation and rejection assertions are intentional. No movement should occur before manual input.

- 1 and 2 change free postures. 3 turns the left actor. 4 faces Player once. Verify depth, collision and unchanged feet as in the core test.
- 5 travels west. Check left facing during and after arrival. Press 5 again during travel for rejection. Press C twice for one cancellation. Try 5 again.
- 6 travels north, east then south around the desk. Check turns and final position near (700, 360). 7 goes directly into the chair. B targets beyond the west wall. N routes around the desk into the right NPC. Expect failure after sustained obstruction and no displacement through a solid.
- Stand Player on the westbound line near (360, 360) and press 5. Move away before two seconds to allow completion. Repeat while holding position until failure. A glancing collision can slide past, so line up the feet.
- 8 with the right NPC seated must reject only the right trip. Reset, press 2 then 8 to move both independently. C stops only the left job.
- 9 seats the left actor. 5 must reject. Put Player at the vacated feet (480, 360) and press 0. Expect false and continued sitting. Clear the aisle and press 0 again. Check both collisions and sorting. Press 9 away from the desk to verify rejection.
- X removes a temporary destination. Expect one failure. Reload during travel, then stop F6 during travel. No late success, duplicate signal or stale lock should occur.
- Re-run res://tests/cutscene_test.tscn for Player and actor movement, blocking, parallel actions and cleanup. Verify the existing F6 room with normal input after playback. The official classroom and its narrative route are outside this test.
