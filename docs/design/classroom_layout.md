# Classroom Greybox

## Purpose and approved layout

`res://scenes/levels/classroom.tscn` is the physical classroom for Scene 001: Awakening. Run it independently with F6. The room is 1280 x 720 world units at `Rect2(0, 0, 1280, 720)`, with a full floor, a 64-unit top wall and 32-unit walls on the other sides. The closed main door occupies a 96-unit section of the right wall. Its collider is separate from the two adjacent wall bodies.

The level uses the existing Player and CameraController. The camera starts in FIXED at `(640, 360)`, zoom `(1, 1)`, with room bounds `Rect2(0, 0, 1280, 720)`. The default 1280 x 720 viewport shows the entire room. No follow target is assigned.

## Plan and coordinates

```text
                             NORTH / FRONT
               Poster          Blackboard           Clock
   +------------------------------------------------------------------+
   | Bookshelf                 Teacher Desk                Main Door  |
   |                                                                  |
   | Window     01               02       03              04   Window |
   |            05               06       07              08          |
   |            09               10       11              12 A        |
   | Window     13 B             14       15              16   Window |
   |                         Rear cross-aisle                         |
   +------------------------------------------------------------------+
```

Numbers identify `StudentDesk01` through `StudentDesk16`. Each desk has a chair directly below it. Player A starts at Desk 12 (row 3, column 4), the future classroom key source. NPC B starts at Desk 13 (row 4, column 1). World-space X increases rightward and Y increases downward.

| Furniture | Placement | Visual size | Collision footprint |
| --- | --- | --- | --- |
| 16 student desks | Columns X = 256, 512, 768, 1024. Visual top Y = 214, 326, 438, 550. Desk pivot Y = top + 44. | 96 x 48 | 80 x 16 centered at the column X and row top + 39 |
| 16 student chairs | Same X. Visual top Y = 274, 386, 498, 610. Chair pivot = chair visual top + 27. | 32 x 32 | 24 x 18 centered at the column X and chair visual top + 21 |
| Teacher desk | Pivot (640, 158), visual top-left (560, 98) | 160 x 64 | 144 x 18 centered at (640, 150) |
| Bookshelf | Pivot (152, 145), visual top-left (88, 85) | 128 x 64 | 112 x 18 centered at (152, 137) |
| Main door | Pivot (1264, 208), visual top-left (1248, 112) | 32 x 96 | 32 x 96 centered at (1264, 160) |

The right wall above the door covers Y = 32 to 112, and the wall below it covers Y = 208 to 688. Top and bottom walls span the full room width. Blackboard, clock and poster are wall-mounted visuals. Windows are wall overlays with solid walls behind them. The desk bodies sit 6 units farther forward than in the initial greybox. Chair and character marker coordinates are unchanged.

## Scene structure

```text
Classroom (Node2D)
  Environment
    Floor
    Walls (five StaticBody2D segments across four sides)
    Blackboard, Clock, Poster, Windows (four)
  WorldObjects (Y-sort enabled)
    TeacherDesk, Bookshelf
    StudentDesk01 ... StudentDesk16 (instances of student_desk.tscn)
    MainDoor
    Player, NPCB (reusable CharacterBody2D instances)
  Markers
  CameraController (existing Camera2D)
  DialogueController, CutsceneController
  Inventory, InventoryController, Grants, ItemUse
  State, Events, Coordinator
```

Each student desk instance is a Y-sorted Node2D with independent `Desk` and `Chair` StaticBody2D children. Both have a `Visual` subtree and a `CollisionShape2D`. `SeatPoint` and `StandPoint` are siblings of the bodies. Teacher desk and bookshelf scenes each have one StaticBody2D with the same visual/collision separation.

## Collision and depth

Collision bodies use layer 1, which the existing Player mask detects. Footprints cover the occupied floor area near each furniture pivot. The existing Player circle has a 10-unit radius centered on its feet. The footprint-to-footprint gap between a desk and its own chair is 25 units. Behind a chair, the gap to the next desk row is 53 units and the rear aisle at the back wall is 48 units. Each gap accommodates the 20-unit Player diameter.

Y-sorting is enabled on `WorldObjects` and on each student desk assembly so the desk and chair sort separately against the Player. Bodies, Player and visual children use the same Z index. The pivot of each piece is at its ground contact line. The artwork extends above the pivot. Player uses its existing foot origin. Floor and wall-mounted visuals are drawn in the Environment layer before WorldObjects.

The palette uses Midnight Navy for walls and outlines, Deep Blue for furniture structure, Muted Blue for the floor, Pale Blue for surfaces, and small pink accents for the poster and door handle. To replace a greybox visual, replace the polygons inside the corresponding `Visual` node with sprites and align the intended contact line to the body's origin. Keep the body, shape, marker nodes, and stable instance names in place. Recheck sprite coverage and footprint clearance after any art changes.

## Markers and initial setup

| Marker | World position | Purpose |
| --- | --- | --- |
| PlayerSpawn | (952, 525) | Safe standing start for setup |
| ASeatPoint | (1024, 525) | Desk 12 chair anchor |
| AStandPoint | (952, 525) | Desk 12 west aisle |
| BSeatPoint | (256, 637) | Desk 13 chair anchor |
| BStandPoint | (184, 637) | Desk 13 west aisle |
| DeskAInteractionPoint | (956, 483) | Desk 12 primary target |
| PaperInteractionPoint | (640, 510) | Provisional folded-paper point |
| DoorInteractionPoint | (1208, 160) | Approach inside the room |
| NPCBApproachPoint | (344, 620) | Existing provisional point only, no route |

Seat anchors deliberately coincide with chairs. Never spawn a walking actor at either anchor. NPC B starts standing at BStandPoint with provisional UP facing. The first physics tick calls try_sit on Desk 13. A blocked transfer reports a setup error. Player A currently has no posture or validated seat transfer API. TASK-0013.2 must supply safe seated presentation and standing before enabling the official awakening. Preserve the original Player controller.

## Scene-local ownership

`scenes/levels/classroom.gd` coordinates setup on the existing root. It validates local bindings and anchor alignment, initializes State from `data/progression/scene_001/scene_001.tres` and registers Events with no story events. Coordinator shares the same dialogue and cutscene nodes as InventoryController and Grants. Player already owns the detector and prompt. NPC B owns Talk and its movement driver. See [Scene 001](../story/scene_001.md) for approved narrative behavior.

The only edges are OPENING → EXPLORATION → CLOSING → COMPLETED. Initial state is OPENING. All five flags start false. No automatic transitions, grants or story actions run. The key_acquired flag is historical. Paper never gates completion. Vase, special desk, paper content and the closing route remain unassigned.

## Manual verification for TASK-0013.1

1. Run `res://scenes/levels/classroom.tscn` directly with F6 in a debug build. Development Preview and Debug Log Interactions are enabled on the classroom root. Expect OPENING, five false flags, 27 targets and seated=true in Output. Check the Remote tree for one set of controllers and a single stationary NPC B.
2. Confirm the full 1280 × 720 room stays fixed. Count four rows of four desks and four windows. Walk with WASD or arrows. Check all aisles, walls, both sides of furniture, the closed door and B. Toggle Visible Collision Shapes. Check separate desk/chair sorting above and below their pivots.
3. Verify the nine markers above. Approach B from below. Use E at all [prepared targets](../technical/interaction_system.md). Check one prompt and matching ID, distance and obstruction. No conversation, acquisition or state change is expected. Tab shows an empty bag and locks movement and world E. Close it to resume.
4. Restart F6 and verify fresh defaults. Disable Development Preview for the setup hold. Movement, world E and Tab remain unavailable. F5 still starts `res://main.tscn` and only checks project startup.
5. During TASK-0013.2 remove the temporary preview and probe assignments and replace the setup hold with the opening director's reservation. Do not carry disabled input flags into a cutscene that must restore exploration. No skip action exists.

Earlier greybox verification predates the current actor placement. Repeat F6 collision and Y-sort checks before accepting this revision.
