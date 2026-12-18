# Camera System

Forget uses a single reusable hybrid Camera2D scene, `res://scenes/camera/camera_controller.tscn`. Its script owns camera behavior independently of Player movement, dialogue, and scene progression. Each gameplay scene should have one active camera instance.

## Configure a scene in the Inspector

1. Add an instance of `camera_controller.tscn` to the gameplay scene as a sibling of the Player or its spawn hierarchy.
2. Set the camera instance's **Transform > Position** to the desired fixed focus. This is relative to the camera's parent. With an untransformed parent it equals the world position. The focus refers to the center of the view, subject to room limits.
3. Under **Startup**, leave **Initial Mode** at **FIXED** for a stationary view. The camera starts at the authored transform and does not track movement.
4. For approved follow shots, set **Initial Mode** to **FOLLOW** and assign a `Node2D` from the same scene to **Initial Follow Target**. A Player, NPC, or marker can be assigned in the Inspector. Without a valid target the scene starts in FIXED at the authored position.
5. Set **Room Limits > Room Bounds** using the room's world-space top-left and size. Set the built-in **Zoom**, **Position Smoothing > Enabled**, and **Position Smoothing > Speed** as needed. The reusable scene defaults to zoom `(1, 1)` and smoothing speed `8.0`, with drag disabled and rotation ignored.

## Runtime API

| Method | Behavior |
| --- | --- |
| `focus_on(world_position: Vector2) -> void` | Switches to FIXED, clears the follow target, and moves toward the requested world position. |
| `set_follow_target(target: Variant) -> void` | Starts following an explicitly supplied, live `Node2D` in the scene tree. Invalid input switches to FIXED at the last focus. `Variant` allows the implementation to reject stale references safely. |
| `set_room_bounds(bounds: Rect2) -> void` | Updates world-space limits. An empty rectangle disables them. |
| `get_camera_mode() -> CameraMode` | Returns the active mode, FIXED or FOLLOW. |
| `get_follow_target() -> Node2D` | Returns the live follow target, or `null`. |

FOLLOW samples the target's global position and lets Camera2D smooth the view. If a target leaves the tree or is freed, the camera switches to FIXED and settles at the last sampled focus, subject to bounds. Mode changes preserve zoom and room bounds.

```gdscript
# From the scene script, after its nodes enter the tree.
$CameraController.set_room_bounds(Rect2(100, 50, 1920, 1080))
$CameraController.focus_on($FixedFocus.global_position)

# Invoke only at an approved follow cue.
$CameraController.set_follow_target($PlayerSpawn/Player)

# Invoke at the approved return cue for a future cutscene.
$CameraController.focus_on($FixedFocus.global_position)
```

Use these calls from an approved cutscene or scene cue to switch focus or return to a fixed shot. Confirm the expected target and return focus with the game designer first.

## Bounds and framing

At a given zoom, the view covers approximately `viewport_size / zoom` world units. To show an entire room with uniform zoom, use the smaller of the width and height viewport-to-room ratios. Prototype Room uses a `1920 x 1080` room and a `1280 x 720` viewport. Its fixed focus is `(960, 540)` and its zoom is approximately `(0.666667, 0.666667)`.

Camera2D limits constrain the visible region when it fits and use integer world coordinates. Fractional bounds are rounded inward. If the view is wider or taller than the room, Camera2D centers that axis and area outside the room can remain visible. Aspect ratio or viewport size changes can alter the framing. The controller preserves the authored zoom. Keep the camera offset at zero when the view needs to stay inside the room.

## Development test scene

Open `res://tests/camera_test.tscn` and press **F6**. It instances Prototype Room and displays the active mode, target, and zoom. Click **Follow Player**, then move with WASD or the arrow keys to see the camera scroll at zoom `1.0`. Click **Fixed Camera** to return to the room center with a zoom that fits the current viewport. The test controls belong to this scene.

## Scene approval

FIXED is the default. FOLLOW requires explicit approval for the scene. Before implementing a narrative scene, confirm its mode, framing, zoom, focus position, and transitions with the game designer. For any approved FOLLOW segment, confirm its target and activation cue. Keep camera configuration in the scene and reuse the existing controller.
