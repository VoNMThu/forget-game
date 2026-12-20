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
    Player (existing CharacterBody2D)
  Markers
  CameraController (existing Camera2D)
```

Each student desk instance is a Y-sorted Node2D with independent `Desk` and `Chair` StaticBody2D children. Both have a `Visual` subtree and a `CollisionShape2D`. `SeatPoint` and `StandPoint` are siblings of the bodies. Teacher desk and bookshelf scenes each have one StaticBody2D with the same visual/collision separation.

## Collision and depth

Collision bodies use layer 1, which the existing Player mask detects. Footprints cover the occupied floor area near each furniture pivot. The existing Player circle has a 10-unit radius centered on its feet. The footprint-to-footprint gap between a desk and its own chair is 25 units. Behind a chair, the gap to the next desk row is 53 units and the rear aisle at the back wall is 48 units. Each gap accommodates the 20-unit Player diameter.

Y-sorting is enabled on `WorldObjects` and on each student desk assembly so the desk and chair sort separately against the Player. Bodies, Player and visual children use the same Z index. The pivot of each piece is at its ground contact line. The artwork extends above the pivot. Player uses its existing foot origin. Floor and wall-mounted visuals are drawn in the Environment layer before WorldObjects.

The palette uses Midnight Navy for walls and outlines, Deep Blue for furniture structure, Muted Blue for the floor, Pale Blue for surfaces, and small pink accents for the poster and door handle. To replace a greybox visual, replace the polygons inside the corresponding `Visual` node with sprites and align the intended contact line to the body's origin. Keep the body, shape, marker nodes, and stable instance names in place. Recheck sprite coverage and footprint clearance after any art changes.

## Markers in the current greybox

The coordinates below describe the existing scene. Its spawn and A/B marker names still reflect the superseded assignment. Align these markers with the approved plan above during future classroom integration.

| Marker | World position | Purpose |
| --- | --- | --- |
| PlayerSpawn | (184, 637) | Initial playable position, at the legacy A stand marker |
| ASeatPoint | (256, 637) | SeatPoint of StudentDesk13 |
| AStandPoint | (184, 637) | StandPoint of StudentDesk13, west of the chair |
| BSeatPoint | (1024, 525) | SeatPoint of StudentDesk12 |
| BStandPoint | (952, 525) | StandPoint of StudentDesk12, west of the chair |
| DeskAInteractionPoint | (188, 595) | Reachable point left of Desk 13 |
| PaperInteractionPoint | (640, 510) | Provisional folded-paper location in the central aisle |
| DoorInteractionPoint | (1208, 160) | Approach to the closed door from inside |
| NPCBApproachPoint | (344, 620) | Provisional destination near Desk 13 |

The seat markers intentionally sit within the chair silhouettes. Use the stand markers for collision-safe character placement. The paper marker and B's approach destination are greybox placeholders. Final placement, approach path, interaction ranges, and related story behavior remain TBD. The scene contains only spatial markers for these features.

## Verification

Godot 4.8 headless loaded Classroom, Prototype Room, and Main Scene. Automated physics checks covered all eight movement directions, all perimeter segments and the closed door, student desk and chair collision, teacher desk, bookshelf, and safe spawn. Using the actual Player circle, shape queries sampled the intended routes at intervals of at most 4 units and confirmed access to the stand and interaction markers. Tests also checked desk counts and numbering, alignment of A/B markers, same-Z nested sorting configuration, and full-room stationary camera framing.


A Compatibility framebuffer check compared rendered pixels with the Player above and below both furniture pivots. It confirmed that the student desk and chair independently occlude the Player from behind and let the Player render in front.

For interactive review, open Classroom with F6, walk between the rows and around the furniture, and try the right-wall door. At desk 01, move above and then below the desk and chair pivots while the silhouettes overlap. Use Debug > Visible Collision Shapes to compare the footprints with the artwork. Manual editor and keyboard playtesting is still pending.
