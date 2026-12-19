# Inventory system

## Scope and wiring

The scene owns the inventory. ItemData resources are shared definitions. InventoryComponent is the only runtime collection. Pickup retirement and use-target completion belong to their respective world instances. Reloading a scene discards all three kinds of runtime state.

Use tests/inventory_integration_test.tscn as a wiring example. Keep node references stable while the scene runs.

1. Instance Player and CameraController. Use FIXED unless explicitly directed otherwise. Keep Player/InteractionDetector and its existing physics masks.
2. Instance DialogueController and assign player and detector. Assign this same dialogue and the camera to CutsceneController. Leave automatic empty unless required.
3. Instance scenes/components/inventory_component.tscn and inventory_controller.tscn. Assign inventory, dialogue and cutscene on InventoryController. Its InventoryUI child owns the slots and inspection panel.
4. Instance item_grant_controller.tscn and assign the same inventory, dialogue and cutscene. Connect world sources to this controller.
5. Add one Node with scripts/components/item_use_controller.gd. Assign bag to InventoryController and failure_feedback to a valid DialogueData. Connect item_used to the scene effects handler. Without this component Space only emits a request.

No global manager or SceneTree pause is involved. Only the integration scene includes the diagnostic controls below.

## Definitions and ownership

In FileSystem choose Create New → Resource → ItemData. Save as a .tres. For a sample key enter test_key, a display name, can_use=true and consume_on_use=true. Do not edit shared definitions at runtime. Duplicate a definition before changing test text.

| Export | Type | Default and use |
| --- | --- | --- |
| item_id | StringName | Empty, assign a stable nonblank ID before adding |
| display_name | String | Empty, shown in the footer and inspection |
| description | String, multiline | Empty, fallback inspection copy |
| icon | Texture2D | null, optional slot image |
| inspect_texture | Texture2D | null, preferred inspection image |
| inspect_text | String, multiline | Empty, preferred inspection copy |
| can_inspect | bool | true |
| can_use | bool | false |
| consume_on_use | bool | false, default policy on successful use |

InventoryComponent uses Dictionary[StringName, ItemData] in insertion order. There is no fixed capacity or stacking. add_item(item: ItemData) and remove_item(item_id: StringName) return bool. Null definitions, blank IDs, duplicates across resource instances and absent removals fail without signals. Re-adding appends. has_item(id) and is_empty() return bool. get_item(id) returns ItemData or null. get_items() returns a new Array[ItemData] with shared references. get_item_count() returns int.

After mutation item_added(item) or item_removed(item_id) fires, then inventory_changed(). Listeners run synchronously. Avoid changing the same item from a mutation listener.

## InventoryController and UI

- open_inventory() returns bool. close_inventory() and toggle_inventory() are synchronous. Duplicate transitions are ignored. is_inventory_open() excludes suspension. is_inspecting() reports visible inspection.
- select_next() and select_previous() wrap. get_selected_item() returns the selected definition or null. inventory_changed refreshes by ID even while closed. Losing the selected item takes its successor at the old index or wraps to zero.
- inventory_opened() and inventory_closed() announce completed transitions. selection_changed(item) may pass null. inspect_requested(item) and use_requested(item) require the matching capability. use_unavailable(item) requests only failure feedback for a non-usable selection. can_attempt_selected(item) checks ownership even for that case. can_use_selected(item) also checks modal state, identity, dependencies and pending Tab. show_use_failure(data) starts a temporary feedback handoff.
- InventoryUI is a layer-25 CanvasLayer. It dims the background and renders a centered 1020 × 232 bottom panel with seven reusable 124 × 104 slots. A sliding index keeps the selection visible. The footer shows the selected name or empty state. InventorySlot preserves aspect ratio and uses a numbered diamond without an icon.
- ItemInspectPanel occupies 1020 × 368 above the bag with a 16 px gap. It chooses inspect_texture, icon, then a diamond. Blank inspect_text falls back to description. Navigation to an inspectable item refreshes the panel at the top. Removing the inspected item, selecting an unsupported item or losing inventory ownership dismisses it.

| Input Map | Keys | Behavior |
| --- | --- | --- |
| inventory_toggle | Tab | Toggle both panels as a unit, opening only the compact bag |
| inventory_previous / inventory_next | A or Left / D or Right | Browse slots, including while inspecting |
| inventory_inspect | E | Toggle inspection |
| inventory_use | Space | Request contextual use in the bag or inspection |
| move_up / move_down | W or Up / S or Down | Scroll inspection by 72 px per press |
| interact / dialogue_advance | E / Space | World activation and dialogue advance in their respective modes |

Mouse controls and keyboard echo do not navigate. The detector still receives E release. Keyboard Tab waits for a subsequent process frame and checks modal ownership again. Held horizontal input is suppressed on close until released.

## Acquisition examples

For a loose key place scenes/components/item_pickup.tscn at a reachable point. Set grants, item and feedback (for example data/dialogue/test/pickup_key.tres). Assign only the loose artwork to pickup_visual. For a container put the pickup below the front edge, assign the container's StaticBody2D as obstruction_body and leave pickup_visual empty. The child Interactable uses the normal E range and obstruction rules. Set acquisition_enabled to toggle access. is_acquired() remains true after removal or consumption.

A scripted event can grant without a world source. This example assumes a Grants node and exported resources.

~~~gdscript
@export var sample_item: ItemData
@export var message: DialogueData

func give_sample(silent: bool) -> bool:
	return $Grants.grant_item(sample_item, null if silent else message)
~~~

ItemGrantController.grant_item(item, feedback = null) returns whether insertion succeeded. Silent grants only require the collection. ItemPickup uses grant_from_source(item, feedback, commit_source). For feedback the controller validates dependencies and reserves dialogue before adding. Inventory signals run first, then the source retires and hides its configured artwork, then item_granted(item) fires. Reentrant requests fail. Dialogue startup follows. If a cutscene takes priority or presentation fails after commit, feedback_failed(item, reason) fires without rollback. Failed insertion leaves the source available.

## Contextual use and examples

Instance scenes/components/item_use_target.tscn. Assign a unique interaction_id and accepted_ids. For a door use door, [test_key], one_time=true and ITEM_DEFAULT. For a lamp use lamp, [test_reusable_item], one_time=false and NEVER. Assign obstruction_body only for that target's own solid body. Place the origin at a reachable point. Set interaction_enabled to disable the target. Override accepts(item) for additional pure gameplay conditions.

ItemUseController listens to use_requested and use_unavailable. A non-usable item goes directly to generic failure feedback without a target query. The next physics tick queries InteractionDetector.query_target(filter) while world interaction stays locked. Closing or changing selection cancels a queued request. The query uses the detector's configured radius (48 by default), layer-2 areas, approach points and layer-1 obstruction rays excluding Player and each target's own body. Nearest clear distance wins. Ties prefer the current target if present, then interaction_id and node path. Locking clears the cached world target. No prompt or interact event is generated by the query.

Assign dialogue, before_use and after_use on ItemUseTarget for world E prompts. After a one-time success E can still show after_use. The target remains ineligible for further item use. A failed attempt from inspection returns to the same panel unless a higher-priority modal takes over.

Compatibility is checked only after picking the nearest available ItemUseTarget. A closer rejection cannot redirect use. evaluate(item) returns ItemUseResult with success, consume_item and optional feedback. ALWAYS and NEVER override consume_on_use. Failed results never consume. Revalidate ownership and nearest target before commit_use(). The target records use and rejects another commit in the same physics frame. One-time targets stay unavailable. The controller snapshots the ID, performs any required removal, closes inventory, then emits item_used(target_id, item, result). Apply the effect once in this handler. Optional success_feedback follows. Example for a scene with a Door node and collision child:

~~~gdscript
func _ready() -> void:
	$UseController.item_used.connect(_apply_use)

func _apply_use(id: StringName, _item: ItemData, _result: ItemUseResult) -> void:
	var door := get_node_or_null("Door") as StaticBody2D
	if id == &"door" and door != null:
		door.hide()
		door.get_node("CollisionShape2D").set_deferred("disabled", true)
~~~

Use target rejection_feedback for a specific denial and controller failure_feedback for missing targets or a missing/invalid rejection resource. See data/dialogue/test/use_rejected.tres and use_failure.tres. feedback_unavailable(item) reports a presentation failure. Missing feedback leaves the bag usable on rejection. Success is already committed if its presentation fails.

## Modal ownership, interruption and cleanup

Priority is Cutscene > Dialogue > Inventory > gameplay. Inventory captures prior movement and interaction flags, reserves through DialogueController, disables gameplay and hides the E prompt. Normal close restores both flags independently. An incoming higher priority owner inherits them before asking inventory to close. Cutscene reservation precedes presentation. Standalone dialogue can be interrupted without a completion event.

Failure feedback keeps the same inventory session and selection hidden. start_inventory_feedback retains the original reservation. Only that run's completion can resume the bag, after completion listeners return. A cutscene or replacement dialogue discards the return. Suspension does not emit a new open/close pair. A press cannot advance the failure it just requested. The final Space is consumed by dialogue.

Inventory watches dependencies leaving the tree, clears pending Tab on exit or focus loss and disconnects inventory listeners on exit. ItemUseController cancels pending work and disconnects on removal. A removed target cannot receive a queued effect. Effects use the captured ID because listeners can remove nodes. Keep gameplay handlers synchronous, check live references and avoid editing shared definitions.

## F6 integration procedure

Run tests/inventory_integration_test.tscn. Watch Output for [PASS] and [FAIL]. R reloads a fresh room. Number keys refer to the top row. Test shortcuts deliberately bypass normal gameplay controls. Allow probes to finish before pressing another key.

1. Start empty. Tab shows 0 / 0. E and Space do nothing. P from empty runs capacity, duplicate, wrapping, selection, inspection removal and flag checks and clears its samples. Press 2 for ten items. Inspect and navigate past slot seven, wrap both ways, reopen and check the last ID. Press 3 during inspection. Check selection and dismissal. Reset.
2. A, upper left. Use E on the pink key and approach the box from below. Hold and tap E rapidly. Expect one grant per source, Vietnamese feedback, no Tab while speaking and a solid box after pickup. Inspect the long document, scroll to its end and browse to the key. Separately reset, press 4 twice and attempt to pick up the existing key. The source must stay visible. Remove the scripted key with 3 and retry.
3. C, lower left. E cannot take the flashlight until 1 enables it. After acquisition toggle again to check retirement. Use the flashlight twice at the pale station. Try the key here before B. NEVER retains even the consumable key. With two or more items, bag open and flashlight selected here, V queues use then switches away and back. Expect zero effects. B sends duplicate requests then retries inside item_used with the bag deliberately reopened. Expect exactly one effect and the test bag open. X arms lamp removal on the next use request. Press Space and expect failure without loss. Reset after X.
4. B, upper right. Try the flashlight on the door or use the key at room center. Check denial, no effect, hidden inventory and safe return to the same selection. At x=1000 approach the horizontal wall from below. The diamond is in range but blocked. From above it accepts the key without consuming it. Press E at the pink door to read the hint. Inspect the key and press Space. Expect one effect, closed panels, consumed key and a passable door. Press E again to check the open-door message without repeating the effect. Inspect the document and press Space to verify failure feedback returns to that document. Revisit A. The key source stays retired. A new scripted key cannot open the door again.
5. D, lower right. E at either diamond starts dialogue or a cutscene. 5 and 6 request them anywhere, including open bag, inspection and failure feedback. An unrelated 5 during active failure is rejected. H during failure chains dialogue on completion. Neither H nor cutscene takeover should restore the old bag. Test 7 (dialogue) and 8 (cutscene) from both closed and open bag. Each starts inside the next inventory visibility change. With the bag already open, 6 checks that inventory_closed cannot reopen it during cutscene preparation. Check entry refuses reopening. Hold Tab during exit, then release and press again. Hold Space through failure and try rapid Tab/E/Space.
6. In gameplay 9 toggles movement and 0 toggles interaction independently. Run P from empty and repeat handoffs with each combination. Check flags after closing. Reset with both enabled, open inventory and press F to remove InventoryController. Expect gameplay recovery. R recreates dependencies. Also reload during inspection, dialogue, queued use and cutscene. Check for stale callbacks or errors.
7. Re-run inventory_core_test, inventory_ui_test (including T/Y simultaneous Tab tests), item_pickup_test, inventory_use_test, dialogue_test and cutscene_test with F6. Verify missing textures, normal E prompt recovery and that no standalone controls changed.

## Limits

Runtime only, one shared controller set per scene. No persistent ownership, stacking, automatic puzzle consequences or cross-scene transfer. Test geometry and Vietnamese text are placeholders. Automated checks cover logic at selected transitions. UI layout, obstruction, keyboard timing, scene teardown and physics require manual Godot verification.
