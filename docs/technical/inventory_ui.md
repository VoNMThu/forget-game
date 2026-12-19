# Compact inventory

Instance InventoryComponent and InventoryController in the same scene. Set Inventory, Dialogue and Cutscene on the controller before entering the tree. The two modal controllers must share the same DialogueController with Player and InteractionDetector assigned. Keep these references stable. No global state or SceneTree pause is used.

## API

- open_inventory() -> bool returns false on missing dependencies, a busy modal or duplicate open. close_inventory() and toggle_inventory() return void. is_inventory_open() -> bool reports the current state.
- get_selected_item() -> ItemData returns the remembered definition even while closed, or null for no selection. select_previous() and select_next() wrap while open. They do nothing with fewer than two items.
- inventory_opened() and inventory_closed() fire once per completed transition. selection_changed(item: ItemData) fires when the selected ID changes, including while closed. It passes null when selection becomes empty. Query current selection after connecting if inventory was already populated.
- inspect_requested(item: ItemData) and use_requested(item: ItemData) require the corresponding capability and a selection. A non-usable selection emits use_unavailable(item) for feedback only. InventoryController handles inspection. A scene can bind one ItemUseController to process use requests. See [Inspection and contextual use](item_use.md).

InventoryComponent is the only owner. Its inventory_changed signal refreshes selection by stable ID. If the ID disappears, use the former index or wrap to the first item. The UI reuses seven slots starting at a sliding index. Missing icons display numbered diamonds.

## Input and compatibility

Tab toggles. A/D or Left/Right arrows navigate. E toggles inspection. W/S scroll while inspecting. Navigation refreshes inspection from the top. Selecting a non-inspectable item or removing the inspected item closes the panel. Space requests use in either panel. An unsupported item triggers use_unavailable for feedback only. Failed attempts resume the same panel. Only key-down events without echo trigger actions. E release reaches the detector to clear its held-key guard. Mouse controls are disabled.

Priority is cutscene > standalone dialogue > inventory > gameplay. DialogueController holds a scene-local inventory close callback and the two original flags. An accepted higher-priority request reserves first, inherits the flags and detaches the callback before closing inventory. Only a normal inventory close restores the flags. Rejected starts leave the inventory untouched. Share the same DialogueController across all three systems.

Keyboard Tab requests wait for the next process frame. Higher-priority starts can take over in either input order. Requests made during playback or in the completion frame are discarded. The physical key must be released before another press. Direct open_inventory and close_inventory calls remain synchronous. Player.ignore_held_horizontal_input suppresses residual horizontal input when closing with a navigation key held because Input.get_vector still observes consumed presses. Normal movement remains unchanged outside this opt-in guard.

## F6 checks

Open tests/inventory_ui_test.tscn. Start empty. Tab should hide the station prompt and lock movement. E and Space should produce no requests. Use the number row in this test scene only.

- 1 loads ten items. 2 adds one. 3 removes the current selection. 4 clears. 0 removes the first item. Repeat while closed and reopen. Verify the selected ID survives earlier removals, deleting the last selected item wraps, and one item stays selected.
- Navigate across positions 7–10 and wrap both ways. Hold D or Right, close with Tab and release the key. Check that movement resumes on a new press. Confirm disabled hints and single request messages in Output. E at the station while closed starts dialogue.
- 5 starts dialogue and 6 starts a cutscene. Both take priority over an open inventory. 9 calls open_inventory directly, including duplicate-open checks.
- 7 and 8 independently toggle prior movement and interaction flags outside modals. Compare Output before and after opening and closing. Restore both flags afterwards.
- In a scratch scene remove InventoryController during an open inventory and verify the surviving Player and detector recover. Run the core test and normal dialogue and cutscene tests separately for regression checks.

## Modal race checks (F6)

Use tests/inventory_ui_test.tscn with Output visible. Let each run finish before the next check. Use Space to advance.

1. Open with Tab, then press 5. Repeat with 6. Expect one inventory_closed with movement=false and interaction=false and a rejected reentrant open. No prompt should flash. After completion both flags should match the original values. Tab must be pressed again to open.
2. Press T for a synthetic Tab tap followed by a cutscene start in the same frame. Press Y in a separate run for the reverse order. Repeat both from an open inventory. The cutscene should start every time. Expect no inventory_opened from either tap, including after exit.
3. Press 6 and try Tab and 9 during entry, the caption and the bar exit. Hold Tab while pressing Space through the end. Release it after exit. Inventory must stay closed until a fresh press. Repeat with 5, including a Tab tap alongside the last Space.
4. Press 5 then 6 before the last line. The standalone dialogue should disappear without a normal completion. The cutscene must keep control. Pressing 5 during the cutscene should fail.
5. Repeat with movement disabled via 7, interaction disabled via 8 and both disabled. Compare the flags printed at the end. Restore them before checking ordinary movement.
6. In a scratch copy assign the automatic cutscene and press Tab during scene entry. Also try an invalid CutsceneData while inventory is open. Invalid data should leave the inventory usable. Remove a required cutscene node during playback and verify no queued Tab reopens it on failure.
