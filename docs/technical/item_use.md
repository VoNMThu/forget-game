# Inspection and contextual use

## Setup

InventoryUI includes ItemInspectPanel. InventoryController handles inspect_requested and exposes is_inspecting(). E toggles it, Tab closes both panels. The selected definition must still be owned and inspectable. W/S scroll in 72 px steps. The movement actions also accept Up/Down. The image uses inspect_texture, icon, then a diamond. Empty inspect_text uses description. Losing the selection or closing the bag dismisses inspection.

Add a Node with scripts/components/item_use_controller.gd. Assign bag to the InventoryController and failure_feedback to a valid DialogueData. Use one controller per bag. Scenes without one retain request-only use behavior.

Instance scenes/components/item_use_target.tscn. Set a unique interaction_id, accepted_ids, one_time and consumption. Use an empty accepted_ids list for a rejecting target. Assign optional success_feedback or rejection_feedback. The target extends the existing Interactable. Place the point within reach, assign obstruction_body only for its own solid geometry, and use the inherited interaction_enabled switch. Keep the target inside the same physics world as Player.

## Resolution and execution

Space in Inventory or Inspect queues the selected ItemData for the next physics tick. A non-usable selection emits use_unavailable and takes the generic feedback path without executing a target. Changing selection cancels pending use even if the player returns to the same slot before that tick. The controller rejects additional pending or executing requests, cancellation, lost input ownership and stale selection. InteractionDetector.query_target(filter) reruns the existing area, distance, ray and tie-break checks while normal interaction is disabled. The filter checks target availability only. It does not check compatibility, update the prompt, enable interaction or emit interacted.

ItemUseTarget.evaluate(item) returns ItemUseResult with success, consume_item and optional feedback. Override accepts(item) for pure puzzle-specific conditions. Never run effects inside queries or validation. After validation the controller verifies the nearest target again. A closer rejection takes precedence over a compatible farther object. Consumption defaults to the item policy and can be forced to ALWAYS or NEVER on success.

On success the target commits its state before synchronous inventory listeners run. A one-time target becomes unavailable for further item use. Configured E dialogue can remain available. A repeatable target permits a new use on a later frame. Required removal is performed on the owning inventory before closing it. Connect ItemUseController.item_used(target_id, item, result) to a scene handler to apply the effect once. The captured ID survives target removal. Do not depend on a live target in this handler. Optional success dialogue follows the signal. No automatic replay occurs if presentation fails.

## Failure and ownership

InventoryController.show_use_failure(data) suspends the existing inventory session. is_inventory_open() returns false while suspended. Suspension and resumption do not emit extra opened/closed events. DialogueController.start_inventory_feedback retains the inventory reservation and saved gameplay flags. Its return callback belongs to that exact run, independent of the dialogue ID. Completion listeners run before the return check so a new dialogue or cutscene can take over. On interruption the return is discarded. Missing or invalid feedback leaves the bag usable and emits feedback_unavailable(item). A failed request does not dispatch item_used or consume an item.

## Interaction dialogue

Assign DialogueController to dialogue and DialogueData resources to before_use and after_use on each target. E in the world shows the current description. E on the door before and after unlocking should show two different messages. Opening it once retires item use while keeping the E interaction available.

## Manual verification

Run tests/inventory_use_test.tscn using F6. Restart to restore the three test definitions.

1. Open with Tab. E on the document displays long Vietnamese text. Scroll to the last line using S and return with W. Use A/D and Left/Right to browse without closing inspection. Check wrapping and scroll reset. Space on the document shows failure feedback and returns to inspection. Space on an applicable item uses it and closes both panels. E returns to the bag. Inspect the key to verify description fallback. Tab closes both. Press 2 during inspection to remove the inspected item.
2. Spawn is below the pale lamp. Select the key and press Space. Expect rejection and a hidden inventory. Hold Space through typing and check a fresh press is needed to advance. Finish and verify the key remains selected, the bag returns and the prompt stays hidden. Close it to recover gameplay.
3. Use the flashlight at the lamp twice. Its color toggles once per successful use, the bag closes and the tool remains. Walk left to the pink door. Use the key to open the passage. Verify the key is gone. Check Output for consumed, owned and open.
4. Stand slightly right of the midpoint between the lamp and blue device (feet around 618, 355). Both are in range. The flashlight must fail on the nearer rejecting device. Walk well away from all stations to check generic feedback.
5. Approach the dark horizontal wall from below at x=850. The diamond is in range but blocked. Go around the wall and use the flashlight from above. Only the clear approach should toggle the diamond.
6. Press 1 during inspection and separately during failure feedback. Finish the cutscene. Neither panel should reopen. Press 3 during a failure to start another dialogue on completion. Finish it and check the bag stays closed.
7. In a scratch copy clear failure_feedback and use an item far from targets. Check the Output warning and usable inventory. Try overriding consumption on the lamp. Temporarily disable movement or interaction before opening, then check both flags after failure, closing and cutscene takeover. Remove a target before resolution to check safe rejection.
8. Run the existing inventory core, inventory UI, item pickup, dialogue and cutscene tests for regression coverage. Production narrative scenes are unchanged.
