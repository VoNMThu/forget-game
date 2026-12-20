extends Node2D

const Interactable = preload("res://scripts/components/interactable.gd")
const CONFIG: SceneProgressionData = preload("res://data/progression/scene_001/scene_001.tres")
const FIXED_TARGETS := [
	"WorldObjects/TeacherDesk", "WorldObjects/Bookshelf", "WorldObjects/MainDoor",
	"Environment/Blackboard", "Environment/Clock", "Environment/Poster",
	"Environment/Windows/WindowLeftUpper", "Environment/Windows/WindowLeftLower",
	"Environment/Windows/WindowRightUpper", "Environment/Windows/WindowRightLower"
]

## Temporary F6 inspection only. Remove when the authored opening takes control.
@export var development_preview := false
@export var debug_log_interactions := false

@onready var _npc: NPCController = get_node_or_null("WorldObjects/NPCB")
@onready var _talk: NPCInteraction = get_node_or_null("WorldObjects/NPCB/InteractionPoint/Talk")
@onready var _state: SceneProgressionState = get_node_or_null("State")
@onready var _events: ProgressionController = get_node_or_null("Events")
var _preview := false
var _targets: Array[Interactable] = []


func _ready() -> void:
	set_physics_process(false)
	_preview = development_preview and OS.is_debug_build() and get_parent() == get_tree().root
	var error := _validate_room()
	if not error.is_empty():
		_fail(error)
		return
	if not _state.initialize(CONFIG) or not _events.initialize():
		_fail("Progression initialization failed")
		return
	_talk.dialogue = $DialogueController
	_talk.coordinator = $Coordinator
	_talk.interaction_id = &"NPCB"
	_talk.debug_probe = _preview
	if not _preview:
		_hold_opening()
	# Run once before Player movement. Physics queries are unsafe in _ready.
	process_physics_priority = -100
	set_physics_process(true)


func _validate_room() -> String:
	for path in ["WorldObjects/Player", "WorldObjects/Player/InteractionDetector",
			"WorldObjects/Player/InteractionDetector/InteractionPrompt", "WorldObjects/NPCB",
			"WorldObjects/NPCB/InteractionPoint/Talk", "WorldObjects/NPCB/PromptPoint",
			"CameraController", "DialogueController", "CutsceneController", "Inventory",
			"InventoryController", "Grants", "ItemUse", "State", "Events", "Coordinator"]:
		if not has_node(path):
			return "Missing node " + String(path)
	if _npc == null or _talk == null or _state == null or _events == null:
		return "Invalid NPC or progression script"
	var dialogue: DialogueController = $DialogueController
	var director: CutsceneController = $CutsceneController
	var bag: InventoryController = $InventoryController
	var grants: ItemGrantController = $Grants
	var coordinator: SceneProgressionCoordinator = $Coordinator
	if dialogue == null or director == null or bag == null or grants == null or coordinator == null or not $ItemUse is ItemUseController or not $Inventory is InventoryComponent:
		return "Invalid gameplay component script"
	if dialogue.player != $WorldObjects/Player or dialogue.detector != $WorldObjects/Player/InteractionDetector:
		return "Dialogue requires the classroom Player and detector"
	if director.dialogue != dialogue or director.camera != $CameraController or director.automatic != null:
		return "Invalid cutscene wiring or unexpected automatic playback"
	if bag.inventory != $Inventory or bag.dialogue != dialogue or bag.cutscene != director or $ItemUse.bag != bag:
		return "Inventory bindings do not share the room controllers"
	if grants.inventory != $Inventory or grants.dialogue != dialogue or grants.cutscene != director:
		return "Invalid grant bindings"
	if _events.progression != _state or coordinator.controller != _events or coordinator.dialogue != dialogue or coordinator.cutscene != director:
		return "Invalid scene coordinator bindings"
	var anchors := {
		"PlayerSpawn": "Player", "ASeatPoint": "StudentDesk12/SeatPoint",
		"AStandPoint": "StudentDesk12/StandPoint", "BSeatPoint": "StudentDesk13/SeatPoint",
		"BStandPoint": "StudentDesk13/StandPoint", "DeskAInteractionPoint": "StudentDesk12/Interactable",
		"DoorInteractionPoint": "MainDoor/Interactable"
	}
	for marker in anchors:
		var point := get_node_or_null("Markers/" + String(marker)) as Marker2D
		var anchor := get_node_or_null("WorldObjects/" + String(anchors[marker])) as Node2D
		if point == null or anchor == null or not point.global_position.is_equal_approx(anchor.global_position):
			return "Missing or misaligned marker " + String(marker)
	for marker in ["PaperInteractionPoint", "NPCBApproachPoint"]:
		if not get_node_or_null("Markers/" + String(marker)) is Marker2D:
			return "Missing provisional marker " + String(marker)
	if $Markers/PlayerSpawn.global_position != $Markers/AStandPoint.global_position or _npc.global_position != $Markers/BStandPoint.global_position:
		return "Actors must start at their own clear StandPoint"
	var paths: Array = FIXED_TARGETS.duplicate()
	for index in range(1, 17):
		paths.append("WorldObjects/StudentDesk%02d" % index)
	for path in paths:
		var target := get_node_or_null(String(path) + "/Interactable") as Interactable
		if target == null or target.interaction_id != StringName(String(path).get_file()):
			return "Missing or mismatched interaction target " + String(path)
		_targets.append(target)
	_targets.append(_talk)
	return ""


func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	if not is_instance_valid(_npc) or not _npc.try_sit(get_node_or_null("WorldObjects/StudentDesk13") as Node2D):
		_fail("NPC B seating failed. Check Desk 13 and the path from BStandPoint to BSeatPoint.")
		return
	if _preview and debug_log_interactions:
		for target in _targets:
			target.interacted.connect(_on_interacted.bind(target))
		print("[Scene 001] ", _state.get_current_state(), " flags=", _state.get_flags(),
				" targets=", _targets.size(), " seated=", _npc.is_sitting())


func _hold_opening() -> void:
	# No automatic unlock. TASK-0013.2 will replace this setup hold with the director.
	var player := get_node_or_null("WorldObjects/Player")
	var detector := get_node_or_null("WorldObjects/Player/InteractionDetector")
	var bag := get_node_or_null("InventoryController")
	if player != null and player.has_method(&"set_movement_enabled"):
		player.call(&"set_movement_enabled", false)
	if detector != null and detector.has_method(&"set_interaction_enabled"):
		detector.call(&"set_interaction_enabled", false)
	if bag != null:
		bag.set_process_input(false)


func _fail(reason: String) -> void:
	_hold_opening()
	push_error("[Scene 001] " + reason)


func _on_interacted(_interactor: Node2D, target: Interactable) -> void:
	print("[Interaction] ", target.interaction_id)


func _exit_tree() -> void:
	set_physics_process(false)
	for target in _targets:
		if is_instance_valid(target):
			var listener := _on_interacted.bind(target)
			if target.interacted.is_connected(listener):
				target.interacted.disconnect(listener)
	_targets.clear()
