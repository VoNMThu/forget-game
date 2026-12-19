# Scene-local item acquisition

Instance one ItemGrantController per inventory. Assign the existing InventoryComponent and the same DialogueController and CutsceneController used by the inventory UI. Silent grants need only the inventory. Configure dependencies before gameplay and keep them stable through synchronous callbacks.

## World sources

Instance scenes/components/item_pickup.tscn at a reachable point. Assign grants, item and optionally feedback. The child Interactable handles E through the normal detector, distance, layer and obstruction rules. For a container assign its obstruction_body and leave pickup_visual empty. For a loose item assign only the removable artwork. Never assign furniture as artwork. The component neither disables physical shapes nor frees the source.

Set acquisition_enabled to toggle availability. is_acquired() stays true for this instance after successful addition, including after removing the item. Reset by loading a fresh scene. A rejected grant leaves the source intact. A duplicate ID never replaces its existing definition.

## Grants and callbacks

Call grant_item(item: ItemData, feedback: DialogueData = null) -> bool for scripted grants. World sources call grant_from_source(item, feedback, commit_source) with a synchronous zero-argument commit callback. A true result means addition succeeded. InventoryComponent remains the sole owner. Its normal item_added and inventory_changed notifications run inside add_item, before the source callback. Observe item_granted(item: ItemData) for committed source and ownership state. Do not edit shared definitions or remove the granted item from an addition listener.

The controller rejects recursive grants during commit and feedback startup. For feedback, reserve_dialogue validates dependencies and data before adding. This synchronous reservation blocks inventory opening and unrelated dialogue, but a cutscene can supersede it. Release immediately before starting normal dialogue. An unavailable presentation after commit emits feedback_failed(item: ItemData, reason: String) without rolling back the source or inventory. Existing dialogue controls handle Space, gameplay locks and inventory handoff. No feedback queue or persistence.

## Manual F6 checks

Run tests/item_pickup_test.tscn. Restart between independent cases. Watch Output and inspect the bag with Tab.

1. Walk left to the pink key. Tap E rapidly and hold it. Expect one grant and one Vietnamese message. Confirm the key disappears before dialogue_started. Try movement, E and Tab during dialogue. Space completes typing, then a fresh press finishes. Verify one key in the bag and normal controls afterwards.
2. Press 3 after picking up the key. Press 6 to check key owned=false and acquired: key=true. No new prompt or pickup should occur at its original position.
3. Restart. Press 2 twice to grant a separate key definition with the same ID. Expect true then false. E at the key must leave it visible without dialogue. Press 3, then try E again. It should succeed.
4. Approach the middle box from below and press E. Confirm the document in inventory. The solid box must remain visible, block movement and no longer offer the item.
5. The pale flashlight on the right starts disabled. Try E, enable it with 1, then collect it. Toggle again after pickup. It must remain unavailable.
6. Press 4 twice for a silent scripted card. Expect one addition. During other grants the item_added callback tries a recursive card grant and should print false.
7. Restart. Press 7 to invalidate the key dialogue. E must leave both source and ownership unchanged. Press 7 again to restore the definition and retry.
8. Restart. Press 5 then collect a world item. The test tries to open inventory during preparation (expect false) and starts a cutscene after commit. Expect feedback_failed, one owned item and an unavailable source. Try Tab during the cutscene. Finish with Space and check ownership with 6 and Tab.
9. Repeat the inventory_ui_test.tscn T/Y, held Tab and previously disabled flag checks in inventory_ui.md. Verify normal navigation, selection and dialogue controls.
