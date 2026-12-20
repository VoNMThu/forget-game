# Interaction System

Forget uses proximity interaction with the nearest valid target. Movement direction and facing do not affect selection. The default reach is 48 world units and physical obstructions block interaction. Press **E** once to try one interaction. Only the current target gets an `[E]` prompt. Holding the key and pressing it without a target have no gameplay feedback.

## Components

- `scenes/components/interactable.tscn` is an Area2D with a small CircleShape2D at its origin. That origin is the primary interaction point. Optional Approach Offsets supply additional local points on the same area, which reports eligibility and emits signals.
- `scenes/components/interaction_detector.tscn` is a child of Player and uses the Player's feet in world coordinates. It queries nearby areas, validates distance and obstruction, and owns a single prompt.
- `scenes/ui/interaction_prompt.tscn` is a world-space, mouse-transparent Node2D badge on Z index 10. It anchors its bottom center at the target's prompt position. Its position is in the gameplay canvas so it follows both FIXED and FOLLOW camera framing.

## Configure an object in the Inspector

1. Instance Interactable under the furniture, door, character, or item. Set its **Transform > Position** to the point from which it should be reachable. Keep the small collision shape at that origin so the broad-phase query covers the exact interaction point.
2. Set **Interaction ID** to a stable scene-unique ID. Use explicit overrides on reusable scene instances, such as `StudentDesk13` and `MainDoor`. Empty or duplicate IDs make event consumers ambiguous, even though the detector can still break ties by node path.
3. Set **Prompt Offset** in the component's local coordinates. Add **Approach Offsets** in the Inspector when the same object should be reachable from more than one side. Place it above the visible object. Move the prompt offset independently when the interaction point is to the side of an object.
4. Set **Obstruction Body** to the single solid body that belongs to this target if its geometry could cross the ray. Leave it empty for an object with no relevant solid body. Keep the interaction point in walkable space. Avoid putting it inside a wall, behind unrelated furniture, or in a space the Player cannot reach.
5. Leave **Interaction Enabled** on for targets that are available on scene entry. Gameplay code can change it later.

The detector's Inspector exposes **Interaction Radius** and **Obstruction Mask**. The default obstruction mask is layer 1, where Player, solid furniture, walls, and the classroom door already live. Interactable areas use named physics layer 2 (`Interactable`), mask 0, with monitoring off. Detection queries only those areas, while rays query solid bodies only.

## Selection and Input Map

Each physics tick, the detector queries a circle for candidates at the Player's feet. It compares the squared world-space distance to each exact approach point against the configured radius squared. The small shapes at the primary and optional side points give the broad phase overlap at the distance boundary. The straight ray to the candidate excludes the Player body and only the explicitly assigned target body. Unrelated furniture and closed doors continue to block the ray.

The nearest clear target wins. A distance tie retains the current valid target, then compares stable IDs and, as a fallback, node paths. A blocked nearer target does not disqualify a farther one. Disabled targets drop their prompt immediately. Removal is handled by the target's tree-exit signal.

The Input Map action `interact` is bound to physical **E**. Input is handled after UI, ignores keyboard echo, and records one request per press. The next physics tick reevaluates the available target before activation. Releasing the key resets the press guard, including when UI consumes the release. Interaction lock clears pending requests. Unlocking while E is held does not activate a target. Space is reserved for future narrative input.

## API and signals

| Component | Member | Behavior |
| --- | --- | --- |
| Interactable | `interact(interactor: Node2D)` | Emits `interacted` only while the component is eligible. The detector supplies distance and obstruction validation. |
| Interactable | `can_interact(interactor: Node2D) -> bool` | Checks enabled state and live references. |
| Interactable | `set_interaction_enabled(enabled: bool)` | Changes availability and emits `availability_changed(enabled)`. |
| Interactable | `get_interaction_position() / get_prompt_position() -> Vector2` | Returns the world position of the detection point or prompt anchor. |
| Detector | `get_current_target() -> Interactable` | Returns the current eligible target or `null`. |
| Detector | `set_interaction_enabled(enabled: bool)` | Locks or unlocks Player interaction independently of movement. Lock clears the selection, prompt, and pending requests. |
| Detector | `is_interaction_enabled() -> bool` | Returns whether activation is enabled. |
| Detector | `try_interact()` | Queues one attempt for the next physics tick if enabled. |
| Detector | `target_changed(previous_target, current_target)` | Emits when selection changes. Either argument may be `null`. |

ItemPickup and ItemUseTarget use the existing interacted(interactor) signal. With a configured DialogueController, E shows before_use until the first successful use and after_use thereafter. A one-time target with after_use can still respond to E while enabled. It no longer accepts another item use.

During inventory use, ItemUseController calls query_target(filter) on the physics tick. The query does not enable world interaction, display a prompt or trigger E. Filter by availability first, then check the nearest clear target's compatibility. See [Contextual use](item_use.md).

## Classroom and manual check

The classroom enables one target on each `StudentDesk01` through `StudentDesk16` and one on `MainDoor`. Each desk assembly includes just one component, so a chair is never a separate target. The desk body may be excluded from its own ray while its chair remains a solid obstruction. Desk 13 and the door use the existing interaction marker coordinates. Other desk points sit in the walkable gap between the desk and chair. Each desk also has two local Approach Offsets for its sides, so the same target is usable from its corners. Selection measures the distance to the closest unobstructed point, including the primary origin. The greybox markers still use the old locations. The [approved layout](../design/classroom_layout.md) assigns Desk 12 to A and Desk 13 to B for future integration. The classroom camera stays FIXED.

Open `scenes/levels/classroom.tscn` and press F6. Walk toward a desk, check for one `[E]` prompt, press and hold E, and look for one `[Interaction] StudentDeskNN` line in Godot Output. Walk away or put furniture between the Player and the interaction point and check that the prompt disappears or moves to a clear object. Try the closed door. It should print `[Interaction] MainDoor` and stay physically closed. Press E in open space and check that Output is unchanged.

The Output logger is in `scenes/levels/classroom.gd`, gated by debug builds and the classroom root's **Debug Log Interactions** toggle. Turn that toggle off or remove that scene-local handler when integrating narrative behavior.

## Limitations

Selection and input activation update on physics ticks. The ray checks one straight line to the authored interaction point. A large object may need a different authored point so the reachable side is clear. The prompt scales with world zoom and is not clamped to screen edges.
