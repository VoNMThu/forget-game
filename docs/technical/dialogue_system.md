# Scene-local dialogue

Instance res://scenes/components/dialogue_controller.tscn once per scene. Assign Player and its InteractionDetector to the two exported references. The child DialogueUI runs on CanvasLayer 20, independent of the camera. Start after all three nodes are ready.

## Authoring

In the FileSystem dock choose Create New > Resource > DialogueData. Save the .tres under data/dialogue. Set a stable nonblank dialogue_id (StringName). Expand lines (Array[DialogueLine]), add slots and choose New DialogueLine for each. Set speaker_id (StringName), speaker_name (String), text (multiline String) and optionally portrait (Texture2D). Named speakers need an ID. Leave the name blank for narration without portrait or heading.

Optionally populate choices (Array[DialogueChoice]) with New DialogueChoice. Give each a unique nonblank choice_id (StringName) within this dialogue and nonblank text (String). At least one line is required. Null entries and whitespace-only text are rejected. Keep resources unchanged during playback. All indices and reveal timing belong to the controller.

## Integration

Export a DialogueData on the scene script. Connect the existing Interactable's interacted signal in the scene script, as in tests/dialogue_test.gd.

~~~gdscript
@export var conversation: DialogueData

func _ready() -> void:
	$Conversation.interacted.connect(_on_interacted)
	$DialogueController.choice_selected.connect(_on_choice)

func _on_interacted(_actor: Node2D) -> void:
	$DialogueController.start_dialogue(conversation)

func _on_choice(dialogue_id: StringName, choice_id: StringName) -> void:
	pass # Handle the stable IDs in the owning scene.
~~~

start_dialogue(data: DialogueData) -> bool returns false for missing dependencies, invalid data, overlap or a start during choice notification. is_dialogue_active() -> bool reports playback. dialogue_started(dialogue_id: StringName) precedes line_changed(line_index: int), starting at zero.

IDLE → TYPING → WAITING_FOR_ADVANCE. Space (dialogue_advance) completes typing or, on a separate press, begins the next line. After the last line it finishes or opens WAITING_FOR_CHOICE at index zero. W/Up and S/Down (dialogue_choice_up/down) clamp selection. Space confirms. Keyboard echoes, mouse and Escape cannot advance or cancel. E remains owned by InteractionDetector.

The controller snapshots Player.is_movement_enabled() and detector.is_interaction_enabled(), then disables both through their setters. Do not replace dependencies or change these flags during playback. For standalone dialogue with no continuing modal owner, cleanup resets the UI and restores both prior flags before choice_selected(dialogue_id: StringName, choice_id: StringName), then dialogue_finished(dialogue_id: StringName, selected_choice_id: StringName). The latter receives an empty choice ID for linear dialogue and can start another dialogue. Tree exit aborts silently. During a handoff the remaining owner controls restoration.

Failed item use suspends Inventory or Inspect through start_inventory_feedback. The original gameplay flags stay locked. After dialogue_finished listeners run, only the matching session may resume its previous panel. A replacement dialogue or cutscene cancels the return. Pickup feedback reserves dialogue before inventory insertion. See [Inventory System](inventory_system.md).

## Modal handoff

A validated standalone start takes priority over inventory. The controller marks dialogue active before asking inventory to hide, preserving the flags from before inventory opened. A valid cutscene may interrupt standalone dialogue without emitting dialogue_finished or selecting a choice. Starts during another dialogue's cleanup remain rejected. Cutscene-owned dialogue never restores the outer lock.

## Presentation

Edit characters_per_second (default 35) on the controller. In dialogue_ui.tscn edit Stack's Theme, panel margins, portrait minimum size and the root accent. The body wraps before reveal and the stack grows upward. Split screen-length passages into separate lines. Choices appear directly below the final line inside the same box. The Space hint stays at the bottom right during selection. Use short choice labels that fit the scroll window. The project default font is used. No branching graph, persistent effects, localization, audio, history, cancellation or final art.

## Manual checks

Open tests/dialogue_test.tscn in Godot and press F6. Walk left to pink or right to pale blue and press E. Check Vietnamese accents, placeholder portraits, narration, timing and stable wrapping. Hold Space, try moving, E and Escape. Verify each separate Space press performs only one step. Try both navigation key pairs, endpoints and mouse clicks. Confirm each result once in Output (take_paper or ignore_paper). Repeat both interactions and verify movement and prompt recovery.

For isolated checks temporarily add calls at the end of the test script's _ready in a scratch copy. Check start_dialogue(DialogueData.new()) returns false with controls unchanged. Disable either component with its setter, start conversation directly, then try starting paper immediately (expect false). Finish and check both getters against their initial values. Repeat with a duplicate choice ID, a single choice, a long list and a supplied portrait. Remove the UI during playback to check lock recovery. Run the original main scene separately to check existing controls and camera.

## Per-run cleanup

`start_dialogue(data, director = null, on_closed = Callable())` accepts an optional zero-argument cleanup for that run. The controller detaches it before invoking it once during normal or interrupted cleanup, before terminal notifications. Rejection before acceptance leaves cleanup to the caller. This callback conveys no success result. Use dialogue_finished and dialogue_interrupted for outcomes.

[Ordinary NPC dialogue](../design/npc_interaction.md) uses this callback for temporary facing. The coordinator's optional fifth `request_dialogue` argument is a synchronous starter taking the shared presenter and the selected DialogueData and returning start acceptance. Its token and listeners are registered first. The default path is unchanged.
