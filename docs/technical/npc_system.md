# Scripted NPC system

## Scope and ownership

Instance `res://scenes/characters/npc.tscn` per actor. This is a stationary, scripted CharacterBody2D. Only explicit commands move it. It reads no Player input and has no patrol, navigation, tracking or persistence. The scene selects content, assigns local bindings and requests events. See [gameplay architecture](gameplay_architecture.md).

~~~text
NPC (CharacterBody2D, npc.gd)
├── VisualRoot
│   ├── Standing
│   ├── Sitting
│   └── FacingIndicator
├── CollisionShape2D
├── InteractionPoint (Marker2D)
│   └── Talk (NPCInteraction extending Interactable)
└── PromptPoint (Marker2D)
~~~

- NPCController owns posture, facing and alignment. Set posture (STANDING by default) and facing_direction (DOWN by default) in the Inspector. The optional movement_settings field accepts a CutsceneAction. Only speed, tolerance and blocked_timeout apply to standalone trips.
- Place the root at the feet under a Y-sorted parent, at the same Z as Player and furniture. The standing and sitting pink placeholders measure 32 × 48 and 32 × 32 px. The dark triangle rotates around the visual center. PromptPoint is 8 px above the silhouette.
- Floating body, layer 1 and mask 1 (Godot defaults), radius 10 px circle at the origin. Both poses keep this footprint. Talk inherits the interaction area on layer 2 with mask 0. The detector checks layer 2 and casts against solid layer 1.
- ScriptedActorMovement owns travel, NPCInteraction owns a temporary turn, DialogueController owns the conversation, CutsceneController owns its jobs and ProgressionController owns event history. Each actor and each scene have independent runtime state.

## Creating and wiring an actor

Example in the room root. Assign text in the Inspector and place West, North and Destination markers as needed. Use stable, unique local IDs.

~~~gdscript
const NPC = preload("res://scenes/characters/npc.tscn")
@export var text: DialogueData
var actor: NPCController

func _ready() -> void:
	actor = NPC.instantiate() as NPCController
	actor.position = $WorldObjects.to_local($West.global_position)
	actor.set_facing_direction(NPCController.FacingDirection.UP)
	$WorldObjects.add_child(actor)
	var talk: NPCInteraction = actor.get_node("InteractionPoint/Talk")
	talk.interaction_id = &"guide"
	talk.dialogue = $Dialogue
	talk.data = text
~~~

For an unanchored seated visual set `actor.posture = NPCController.Posture.SITTING` before adding it, at a clear position. Use `set_posture`, `get_posture` and `is_sitting` for free poses. Invalid values and equal assignments emit no change. Active travel prevents posture changes. An anchored sitter cannot be made standing through the property.

For a physical seat, start standing at the desk's StandPoint and call the following once during a physics tick after the scene is ready.

~~~gdscript
func seat_for_test() -> bool:
	return actor.try_sit($WorldObjects/TestDesk)

func leave_seat() -> bool:
	return actor.try_stand()
~~~

The current unrotated StudentDesk has SeatPoint 72 px east of StandPoint. Alignment begins within 2 px. Separate overlap checks and a foot-circle sweep validate the transfer. The actor and its own chair are excluded from the sweep. The chair is included at the standing destination. A seated root shares the chair footprint, keeping both bodies enabled. No collider remains in the empty aisle. Blockers preserve the original pose and position. Do not move or delete occupied furniture. A free seated visual has no desk for STAND_ACTOR. See [seating constraints](npc_movement.md).

## Facing and interaction

`set_facing_direction` and `get_facing_direction` use DOWN, LEFT, UP and RIGHT. `face_towards(world_position)` uses the dominant axis with horizontal ties. `set_scripted_facing(direction)` accepts a vector. Zero-length directions retain facing. `posture_changed(previous_posture, current_posture)` and `facing_changed(previous_direction, current_direction)` expose updated state only on change. `get_facing_revision()` also advances for an explicit same-direction command, so that command can supersede an older temporary turn.

World E uses [InteractionDetector](interaction_system.md), default reach 48. The NPC excludes its own body from line of sight. When anchored, InteractionPoint sits 5 px below the feet to clear the chair edge. Furniture and walls still occlude it. Gate, enabled state, movement ownership, current target, presenter and Player must all permit the request. Losing a restriction never dispatches E automatically.

For an event-backed conversation set Talk.coordinator, event_id and optionally flag in addition to the ordinary wiring. Register the event first and share the same DialogueController. The [progression coordinator](progression_system.md) reserves a token and subscribes before invoking the starter. NPCInteraction rechecks the nearest clear target after synchronous event_started callbacks. A failed start fails the event. Only matching successful dialogue completion can set the flag.

On accepted ordinary E, Talk snapshots the current direction immediately before turning once toward the Player. Each run has a session ticket and expected facing revision. The optional on_closed callable of [DialogueController](dialogue_system.md) runs once before terminal notifications, including interruption. Rejected starts release the turn immediately. Cleanup only restores the matching ticket if the NPC still owns the turn and no movement is active. Repeated interactions take fresh snapshots. No progression flag stores a direction. Unrelated completion signals do not perform cleanup. Cutscene dialogue never installs this callback.

Priority is Cutscene > Dialogue > Inventory including Inspect > gameplay. The shared presenter and director reserve input, transfer prior movement and detector permissions and restore them independently. Neither NPC nor its callbacks release Player input. A deferred event is a new request and must validate again.

## Waypoints and outcomes

~~~gdscript
func depart() -> void:
	var points: Array[Marker2D] = [$North, $Destination]
	var job := actor.move_along(points)
	if job.outcome == ScriptedActorMovement.Outcome.REJECTED:
		print(job.failure)
		return
	job.finished.connect(_trip_ended, CONNECT_ONE_SHOT)

func _trip_ended(outcome: int, reason: String) -> void:
	if outcome == ScriptedActorMovement.Outcome.FAILED:
		print("Route failed ", reason)
~~~

Pass one marker for a direct trip. Defaults are 80 px/s (Player 160), 2 px tolerance and 2 s continuous stall. Settings must be positive and finite. The accepted job snapshots settings and the ordered marker list and reads world positions. It caps velocity by remaining distance per physics tick, faces the target and calls move_and_slide. Meaningful approach resets the timer even during sliding. A sustained stall fails at the last valid position. No snapping, automatic retry or generic rollback occurs.

The internal job goes from PENDING to REJECTED or RUNNING. Only RUNNING jobs emit `finished(outcome, reason)` once for COMPLETED, FAILED or CANCELLED. `stop()` cancels the original handle. Velocity and the actor-local reservation clear before notification. Missing markers, seated actors and overlap reject starts. Dependency loss terminates travel. `ScriptedActorMovement.busy(actor)` exposes ownership. The NPC ticks standalone jobs and the director ticks its own jobs. Never drive a returned handle separately.

## Stand, move and speak

In a CutsceneData resource create two CutsceneStep entries. Bind guide to the anchored NPC and corner and exit to reachable Marker2D nodes in the director's bindings, relative to that director.

| Step | Mode | CutsceneAction settings |
|---|---|---|
| 1 | SEQUENTIAL | STAND_ACTOR with target_id guide |
| 2 | PARALLEL | MOVE_ACTOR with target_id guide, waypoint_ids [corner], destination_id exit. DIALOGUE with a valid DialogueData in the same step. |

To seat first use SIT_ACTOR with target_id guide and seat_id bound to the entire desk root. SIT_ACTOR and STAND_ACTOR append IDs 13 and 14. Existing values 0–12 remain unchanged. Validation projects posture through the sequence. The same actor cannot move, face or change posture twice concurrently. Distinct actors and compatible presentation channels may run together. A step waits for all jobs. Explicit FACE_DIRECTION and movement retain their resulting direction after cutscene text.

~~~gdscript
func play_once(movie: CutsceneData) -> void:
	var director: CutsceneController = $Director
	if not director.cutscene_failed.is_connected(_movie_failed):
		director.cutscene_failed.connect(_movie_failed)
	if not director.start_cutscene(movie):
		print("Start rejected ", director.last_error)

func _movie_failed(id: StringName, reason: String) -> void:
	print("Cutscene failed ", id, " ", reason)
~~~

For a shared director filter notifications by the expected ID. For progression-owned playback use `request_cutscene(event_id, movie, destination)` instead of starting twice. Rejection returns false. A failed required job stops remaining owned jobs, clears owned dialogue and reports cutscene_failed. Successful playback reports cutscene_finished after cleanup. Only success can complete the progression event. Prior successful physical actions persist. See [cutscene contracts](cutscene_system.md).

## Manual acceptance in the existing room

Use F6 on `res://tests/npc_core_test.tscn` in a debug build. Read Output and Debugger. The following are expected checks, not recorded results. R reloads the room. Use a fresh run between independent failures.

### Seated sequence

Enable **Seated Sequence** on the root for this run only. After the original startup assertions, the first physics tick seats the left NPC at the real desk and faces it UP, different from spawn DOWN. Approach directly from below, clear of the horizontal aisle. Press E. Expect DOWN during greeting, locked Player movement and world E, then UP on the last Space. The greeting sets visited and defers departure until its lifecycle notification returns. The actor stands, walks North → East → South and speaks in parallel. Dismiss early on one run, then wait for travel on another. Require both jobs to finish, final facing DOWN, zero velocity, restored permissions, one completion and state north. Look for `[NPC test] Departure completed once`.

For blocked standing, approach from the west and stand between the chair and StandPoint within reach of the speaker. Finish E there. Expect the seated position to remain, state start, no departure completion and a failure diagnostic. For an interruption use I during greeting. The interrupted event must not launch departure. Turn Seated Sequence off for the checks below.

### Coverage matrix

| Area | Actions and expected results |
|---|---|
| Core | Startup assertions cover poses, four directions, diagonal ties, invalid and repeated values, signal arguments, independent actors and feet. Walk against both actors and around them to check collisions and Y-sort. |
| Movement | Follow [the movement controls](npc_movement.md). Use 5 twice for overlap, C twice for cancellation, 6 for ordered travel, 7/B/N for chair/wall/NPC, X for lost waypoint. Block 5 briefly then continuously with Player. Verify last facing, zero final velocity and one terminal result. |
| Seat | Use 9 then 0 with and without Player on StandPoint. Check position, posture, collision, prompt and sorting. Try 5 while seated. H rejects missing actor and wrong seat root. |
| Facing | Follow [ordinary dialogue cases](../design/npc_interaction.md). 3 twice sets UP. Speak from west, require LEFT then UP. Rotate again to RIGHT and speak from below for DOWN then RIGHT. Repeat while sitting. U tests unrelated completion, J rejected start, O newer same-direction ownership and I cutscene interruption. On a fresh run, stand below the left actor and start E. Press K and wait for the movement ownership message before finishing text. The actual westbound movement must retain LEFT. |
| Eligibility | Approach without E. Check prompt tracks posture. Test E beyond reach and across solids. Q then E at the right actor reduces reach during reservation. Expect failure without turning and a fresh press after recovery. Z toggles the left gate, V toggles its independent enabled state. Close either, run 5 and verify travel completion does not reopen it. |
| Cutscenes | T then Y covers seating and ordered standing. P tests movement with speech. Use 2 then P for two moving actors. G rejects dual movement, move plus face, move plus sit and conflicting postures. F times out while speech remains open. During two-actor P press Delete while the right NPC moves to remove it. Expect one failure, stopped left actor and closed dialogue. Reload with R. |
| Input | Tap E, Space and Tab rapidly or hold each through dialogue, preparation, completion and failure. Check one action per press, no bag flash and no stuck locks. M and L toggle prior movement and interaction permissions independently. Run P and F with each disabled, then both. Check the original flags return. Reload or stop during active presentation. |

Repeat [existing F6 regression scenes and F5 startup](progression_system.md) for Player, camera, targeting, choices, inventory, cutscene movement and events. F5 starts `res://main.tscn` only. This room uses test-only content. No official classroom route, art, animation or persistence is included.
