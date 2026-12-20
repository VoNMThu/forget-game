# Scene 001: Prologue — Awakening

Status: Approved Scene 001 design for full placeholder integration, including mandatory and optional content. The current setup milestone prepares the room only. Narrative playback and item grants are pending. Dialogue remains in Vietnamese.

## 1. Overview

Player A starts at Desk 12 (row 3, column 4). This desk is the classroom key source after the required conversation. NPC B starts at Desk 13 (row 4, column 1).

- Scene order: 1 (opening)
- Target playtime: 6–7 minutes (subject to playtesting)
- Location: Classroom 11O9 (letter O)
- Camera: FIXED, centered at (640, 360), zoom (1, 1), 1280 × 720 room and reference viewport. No follow target.
- Puzzle: None; scripted key-search progression
- Player choices: Dialogue and optional item inspection
- Interactions: Environment, items and NPC B
- Narrative goals: Introduce A's amnesia, the unfamiliar situation, the relationship between A and B (acquaintances, not close friends), and the goal of leaving the classroom. Do not directly reveal the tragedy.
- Design goals: Introduce movement and interaction through exploration; establish unease through the environment.
- Environment: No occupants other than A and B; orderly desks, locked main door, sealed windows, quiet ambience.

## 2. Controls and functional rules

| Input | Behavior |
|---|---|
| WASD / arrow keys | Continuous eight-direction movement with four-direction sprite animation |
| E | Interact with an available target |
| Space | If text is still revealing, reveal the entire current line. Otherwise advance to the next dialogue line or segment. Do not skip the entire conversation. |
| Tab | Toggle inventory |
| A/D or Left/Right | Select an item in Inventory or Inspect |
| E in Inventory | Toggle Inspect for a readable item |
| W/S or Up/Down in Inspect | Scroll the text |
| Space in Inventory or Inspect | Request use of the selected item |

Inventory is keyboard-only. Tab closes Inspect with the bag. Inventory is unavailable during Dialogue and Cutscene, including preparation and cleanup. Priority is Cutscene > Dialogue > Inventory including Inspect > gameplay. Movement and world interaction are locked by the owning modal. Transfer their prior states independently and restore them only after the final owner releases control. Held or queued keys cannot advance the next presentation. Cutscenes cannot be skipped.

Interaction and contextual use share the 48-world-unit range and clear line-of-sight checks. Select the nearest eligible target before testing item compatibility. A rejected use must not redirect to a farther target.

## 3. Progression

1. Opening quote, awakening conversation and fragmented memory cutscene.
2. A stands up; enable free exploration.
3. Inspect the locked main door and complete the mandatory key conversation with B.
4. Enable key acquisition at A's desk only after that conversation finishes.
5. Acquire the classroom key and return to the door.
6. Open inventory, select the key, and press Space. Unlock the door and play the closing sequence.

## 4. Opening and awakening

Display the opening quote on black using the existing fullscreen SHOW_TEXT cutscene action. A fresh Space advances it.

> Có những tội lỗi không được gây ra bằng hành động…

Original English reference: “Some things haunt you not because you acted…”

Begin the classroom cutscene. Play fabric rustling as A moves.

- **B (girl):** “…Tỉnh rồi à?”
- *Short pause.*
- **A:** “…”
- **A:** “Đây là… lớp mình à?”
- **B:** “Ừ. 11O9.”
- **A:** “… chỉ có hai đứa mình thôi à??”
- **B (classmate):** “…”
- **B:** “Tớ cũng không rõ…”
- *Play the fragmented memory cutscene.*
- **A:** “…Cậu nhớ được gì không?”
- **B:** “Không hẳn.”
- **B:** “…Chúng ta không ra khỏi đây được.”
- **A:** “Không ra được?”
- **B:** “Tớ đã thử rồi.”
- **B:** “Cửa bị khóa, cửa sổ không mở được, với lại dù chúng ta ra khỏi lớp cũng không biết bên ngoài như nào….”

A stands up. Enable player movement.

## 5. Free exploration

### Environmental interactions

| Target | Player-facing text / dialogue |
|---|---|
| Ordinary student desk / teacher's desk | “Một chiếc bàn bình thường” |
| A's desk before key-search activation | “Một chiếc bàn học bình thường” |
| Desk with flower vase | “Mặt bàn chi chít những vết trầy và dấu tẩy xóa cũ.” |
| B's desk | “Một chiếc bàn học bình thường” — B: “Không có gì ở đây đâu.” |
| Blackboard | “Một chiếc bảng đen bình thường” → “Có những hình vẽ kì quái.” → Display eye image → “Trông chúng như đang quan sát ta ấy nhỉ.” |
| Bookshelf | “Có những cuốn sách xếp lộn xộn.” → “Chúng chỉ là những cuốn sách tham khảo bình thường.” |
| Flower vase | “Hoa vẫn còn tươi.” |
| Poster | “Tờ báo cũ nói về những hiện tượng kì lạ xuất hiện ở trường.” → “Một bức tranh đã bị xé rách” → “Phần bị xé không còn ở đây” |
| Clock | “Kim đồng hồ không hoạt động” → A: “Bây giờ… là mấy giờ rồi?” → B: “Không biết… ở đây lúc nào cũng thế” |
| Window | “Cửa sổ đóng kín” → “Chỉ có thể thấy những khoảng tối mịt” |
| Locked main door | “Cửa bị khóa.”; initiate mandatory key conversation on first qualifying inspection. |

### Direct interaction with NPC B

Play one of the following conversations per direct interaction, in listed order. After the third, return to the first. For an accepted ordinary interaction B faces A once, then restores the direction captured immediately before the interaction when that dialogue ends. Rejection or interruption restores it only while the session still owns the turn. Explicit cutscene facing and movement take precedence. Cutscene dialogue has no automatic restoration.

- **B:** “Cậu hỏi đây là đâu à? Lớp học của chúng ta mà?”
- **B:** “Tại sao lại ở đây? Tớ cũng ko biết”
- **B:** “Tớ tên là gì? Cậu làm tớ buồn đấy”

### Optional paper item

Place a folded paper clearly visible in a walkable aisle. After collection, the paper can be reread through Inventory Inspect. It is optional throughout and never gates completion.

Initial inspection: “Trang giấy bị gấp cẩu thả”

**Choice 1 — “Xem”**

- “Trang giấy bị ướt. Mực loang lổ, gần như không thể đọc được chữ trên giấy.”
- “…lực điện trường… không phụ thuộc… đầu và cuối… độ dịch chuyển… Thế năng… khả năng sinh công… đang xét.”
- Add the paper to inventory. “Đã giữ lại trang giấy.”

**Choice 2 — “Bỏ qua”**

- “Đã đặt mẩu giấy lại chỗ cũ”
- Leave the paper available in the room. The player may return and collect it later.

## 6. Locked door and key search

Trigger the mandatory conversation when the player inspects the locked door during initial exploration.

- **A:** “Khóa thật rồi…”
- **A:** “Có chìa không?”
- **B:** “…Có lẽ là có.”
- **A:** “Ở đâu?”
- **B:** “Trước giờ cậu là người giữ mấy thứ đó mà”
- **A:** “Tớ á?”
- **B:** “Ừ.”
- **B:** “Chìa khóa lớp, sổ đầu bài, mấy thứ linh tinh của lớp.”
- **A:** “Tại sao tớ lại giữ mấy thứ đó?”
- **A:** “…Tớ không nhớ”
- **B:** “Thử tìm lại xem.”
- **B:** “Cậu là lớp trưởng mà. Có khi cậu cất đâu đó.”

After the conversation finishes, enable key acquisition and return control to the player. Repeated inspection while the door is still locked displays “Cửa bị khóa.” without repeating the mandatory conversation.

### Other desks during key search

During key search the following repeatable dialogue takes precedence over individual descriptions for all other student desks, including special desks. Desk 12 remains the key source.

- **B:** “Không sao, ở đây thêm chút cũng chẳng mất gì mà...”
- **B:** “Bên ngoài có khi rất nguy hiểm đấy.”

### A's desk

Before the mandatory key conversation finishes, show only “Một chiếc bàn học bình thường”. Do not grant the key.

After the conversation finishes, interacting with A's desk grants the classroom key and displays “Nhận được chìa khóa lớp”.

- **A:** “Có rồi!”
- **B:** “…”

After key acquisition, inspecting Desk 12 displays “Một chiếc bàn học bình thường”. Never grant the key twice.

## 7. Unlocking the door and closing sequence

A returns to the main door. The required unlock flow is Inventory → Key → Use. Direct door interaction must not unlock the door or substitute a dialogue choice for inventory use.

Failed key use displays dialogue. Keep the item and selection, then restore the suspended Inventory or Inspect panel only if it still owns the session and no higher modal has taken over.

On successful key use, keep the classroom key in Inventory. Acquisition history remains independent of current item ownership.

1. Play the key-in-lock sound and open the door.
2. Play a subtle echo suggesting an empty space beyond.
3. B approaches A.
4. Play the closing dialogue:

- **B:** “…Chúng ta không biết ngoài đó có gì đâu.”
- **A:** “…Nhưng cũng không thể cứ ở đây mãi.”

After the final line, fade to black and remain black until the future Scene 002 transition is implemented.

## 8. Technical requirements

- Godot 4 / GDScript; eight-direction movement, four-direction animation.
- Support external movement locking for scripted sequences and inventory.
- Use scene-local progression state to gate key acquisition and track item collection and door state. This is not a persistent narrative choice flag.
- Prevent duplicate item acquisition.
- No save system, gallery, persistent choice flags or Story Rewind implementation in this scene.
- Separate dialogue content from reusable systems.
- Do not implement unresolved requirements without owner approval.

## 9. Art direction and layout

Approved direction: minimalist pixel art, predominantly blue, with restrained pink/red accents to evoke psychological unease.

Original spatial reference (not final art):

![Original classroom layout](scene_001_layout.webp)

- Reference layout: 16 student desk/chair sets in a 4 × 4 arrangement, teacher's desk, blackboard, bookshelf, clock, poster, right-wall main door and two windows on each side.
- Preserve readable walking aisles and clear interaction targets.
- Required assets: A and B sprites, B portrait, classroom environment, desk/chair props, vase, folded/wet paper, eye illustration, torn poster, closed/open door, sitting/standing poses.
- Final layout, sprite scale, tile size and palette values remain TBD. Concept variations are not approved production assets.

## 10. Audio requirements

- Quiet ambient BGM.
- Fabric rustling during awakening.
- Footsteps.
- Interaction chime.
- Locked-door sound.
- Key-in-lock sound and door opening sound.
- Subtle echo during closing sequence.

## 11. Remaining decisions (TBD)

- Opening pauses, memory imagery, audiovisual timing and final presentation.
- Exact flower vase, associated desk and paper positions. Final art and layout refinements require approval.
- B's approach path and the future Scene 002 transition beyond the black hold.
- Validate target playtime through playtesting.

## 12. Acceptance checks

- A cannot acquire the key before completing the locked-door conversation.
- A's desk displays the approved ordinary-desk text before that gate opens.
- Other-desk key-search dialogue repeats on subsequent eligible interactions.
- Skipping the paper leaves it collectible later.
- Space first completes a partially revealed line, then advances on the next press.
- Inventory locks movement while open.
- Door unlock requires Inventory → Key → Use.
- All approved Vietnamese dialogue remains intact.
- Failed key use preserves ownership. Successful unlock keeps the key.
- The three direct conversations wrap in order. Ordinary dialogue restores B's prior facing.
- The optional paper remains readable in Inspect. Completion never requires the paper.
- The closing fade holds on black.
