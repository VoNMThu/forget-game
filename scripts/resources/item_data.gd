class_name ItemData
extends Resource

## Stable definition ID. Treat shared definitions as read-only during play.
@export var item_id: StringName
@export var display_name: String
@export_multiline var description: String
@export var icon: Texture2D
@export var inspect_texture: Texture2D
@export_multiline var inspect_text: String
@export var can_inspect := true
@export var can_use := false
## Default policy for a future successful use. Inventory never consumes automatically.
@export var consume_on_use := false
