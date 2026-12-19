class_name CutsceneStep
extends Resource

enum Mode { SEQUENTIAL, PARALLEL }

@export var execution_mode: Mode = Mode.SEQUENTIAL
@export var actions: Array[CutsceneAction] = []
