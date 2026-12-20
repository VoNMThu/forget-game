# Scene 001: Prologue — Awakening

Status: Revised design specification. Dialogue and player-facing text remain in Vietnamese; functional descriptions are in English. Approved rules below supersede earlier drafts.

## 1. Overview

Player A starts at Desk 12 (row 3, column 4). This desk is the classroom key source after the required conversation. NPC B starts at Desk 13 (row 4, column 1).

- Scene order: 1 (opening)
- Target playtime: 6–7 minutes (subject to playtesting)
- Location: Classroom 11O9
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
| Mouse | Select an inventory item and its Use action |

Movement is locked while inventory is open and during the opening scripted sequence. Restore movement when the relevant blocking state ends; closing inventory must not override a cutscene lock.

## 3. Progression

1. Opening quote, awakening conversation and fragmented memory cutscene.
2. A stands up; enable free exploration.
3. Inspect the locked main door and complete the mandatory key conversation with B.
4. Enable key acquisition at A's desk only after that conversation finishes.
5. Acquire the classroom key and return to the door.
6. Open inventory, select the key, and select Use. Unlock the door and play the closing sequence.

## 4. Opening and awakening

Display a black screen with the opening quote:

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

Approved dialogue content (selection and sequencing are TBD):

- **B:** “Cậu hỏi đây là đâu à? Lớp học của chúng ta mà?”
- **B:** “Tại sao lại ở đây? Tớ cũng ko biết”
- **B:** “Tớ tên là gì? Cậu làm tớ buồn đấy”

### Optional paper item

Place a folded paper clearly visible in a walkable aisle.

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

After the conversation finishes, enable key acquisition and return control to the player.

### Other desks during key search

Play the following dialogue on repeated interactions with other desks during the key-search phase. It is not a one-time event.

- **B:** “Không sao, ở đây thêm chút cũng chẳng mất gì mà...”
- **B:** “Bên ngoài có khi rất nguy hiểm đấy.”

### A's desk

Before the mandatory key conversation finishes, show only “Một chiếc bàn học bình thường”. Do not grant the key.

After the conversation finishes, interacting with A's desk grants the classroom key and displays “Nhận được chìa khóa lớp”.

- **A:** “Có rồi!”
- **B:** “…”

## 7. Unlocking the door and closing sequence

A returns to the main door. The required unlock flow is Inventory → Key → Use. Direct door interaction must not unlock the door or substitute a dialogue choice for inventory use.

On successful key use:

1. Play the key-in-lock sound and open the door.
2. Play a subtle echo suggesting an empty space beyond.
3. B approaches A.
4. Play the closing dialogue:

- **B:** “…Chúng ta không biết ngoài đó có gì đâu.”
- **A:** “…Nhưng cũng không thể cứ ở đây mãi.”

The transition after the final line is TBD pending Scene 2.

## 8. Technical requirements

- Godot 4 / GDScript; eight-direction movement, four-direction animation.
- Support external movement locking for scripted sequences and inventory.
- Use scene-local progression state to gate key acquisition and track item collection and door state. This is not a persistent narrative choice flag.
- Prevent duplicate item acquisition (proposed implementation safeguard).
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

- Exact item-use range and feedback when using the key away from the door; whether the key is consumed.
- Repeat inspection behavior for the main door and A's desk after acquisition; exact precedence between special desk dialogue and repeated key-search dialogue.
- Whether collected paper can be reread in inventory.
- Inventory availability during cutscenes/dialogue; movement lock ownership details.
- Opening quote duration, pauses, memory imagery and cutscene skip rules.
- Exact vase and paper positions; final classroom layout and camera framing.
- B's approach path and transition after closing dialogue.
- Confirm whether classroom identifier 11O9 uses letter O or digit zero.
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
