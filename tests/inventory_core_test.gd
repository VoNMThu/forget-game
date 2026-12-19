extends Node

const KEY_ITEM: ItemData = preload("res://data/items/test/test_key.tres")
const DOCUMENT: ItemData = preload("res://data/items/test/test_document.tres")
const REUSABLE: ItemData = preload("res://data/items/test/test_reusable_item.tres")
const BULK_COUNT := 1000

@onready var _inventory: InventoryComponent = $Inventory
@onready var _other: InventoryComponent = $OtherInventory

var _checks := 0
var _failures := 0
var _events: Array[String] = []


func _ready() -> void:
	_inventory.item_added.connect(_on_added)
	_inventory.item_removed.connect(_on_removed)
	_inventory.inventory_changed.connect(_on_changed)
	_check(_inventory.is_empty() and _inventory.get_item_count() == 0, "Starts empty")
	_check(_inventory.get_item(KEY_ITEM.item_id) == null, "Missing lookup returns null")
	_check(_inventory.add_item(KEY_ITEM), "Add key")
	_check(_events == ["added:test_key", "changed:1"], "Add signals in order")
	_events.clear()
	_test_rejections()
	_test_ownership()
	_test_bulk()
	var status := "PASS" if _failures == 0 else "FAIL"
	print("[InventoryCore] %s | checks=%d failures=%d" % [status, _checks, _failures])


func _test_rejections() -> void:
	var duplicate_key := ItemData.new()
	duplicate_key.item_id = KEY_ITEM.item_id
	var blank := ItemData.new()
	_check(not _inventory.add_item(KEY_ITEM), "Reject duplicate reference")
	_check(not _inventory.add_item(duplicate_key), "Reject another definition with same ID")
	_check(not _inventory.add_item(null), "Reject null")
	_check(not _inventory.add_item(blank), "Reject empty ID")
	blank.item_id = &"   "
	_check(not _inventory.add_item(blank), "Reject whitespace ID")
	_check(not _inventory.remove_item(&"missing"), "Reject missing removal")
	_check(_events.is_empty(), "Rejected operations emit nothing")
	_check(_inventory.get_items() == [KEY_ITEM], "Original definition retained")


func _test_ownership() -> void:
	_check(_inventory.add_item(DOCUMENT), "Add document")
	_check(_inventory.add_item(REUSABLE), "Add reusable item")
	_check(_inventory.get_items() == [KEY_ITEM, DOCUMENT, REUSABLE], "Insertion order")
	_check(_inventory.get_item(DOCUMENT.item_id) == DOCUMENT, "Lookup by ID")
	var snapshot := _inventory.get_items()
	snapshot.clear()
	_check(_inventory.get_item_count() == 3, "Clearing snapshot preserves ownership")
	_check(_other.is_empty() and _other.add_item(DOCUMENT), "Second inventory shares definition")
	_events.clear()
	_check(_inventory.remove_item(DOCUMENT.item_id), "Remove document")
	_check(_events == ["removed:test_document", "changed:2"], "Removal signals in order")
	_check(not _inventory.has_item(DOCUMENT.item_id), "Removed ID absent")
	_check(_inventory.get_item(DOCUMENT.item_id) == null, "Removed lookup returns null")
	_check(_other.get_items() == [DOCUMENT], "Independent ownership")
	_check(_inventory.add_item(DOCUMENT), "Re-add document")
	_check(_inventory.get_items() == [KEY_ITEM, REUSABLE, DOCUMENT], "Re-added item goes last")


func _test_bulk() -> void:
	var accepted := 0
	for i in BULK_COUNT:
		var item := ItemData.new()
		item.item_id = StringName("bulk_%d" % i)
		if _other.add_item(item):
			accepted += 1
	_check(accepted == BULK_COUNT and _other.get_item_count() == BULK_COUNT + 1, "Add 1000 unique items")
	_check(_inventory.get_item_count() == 3, "Bulk additions remain local")


func _on_added(item: ItemData) -> void:
	_events.append("added:%s" % item.item_id)
	_check(_inventory.get_item(item.item_id) == item, "Added item visible during signal")


func _on_removed(item_id: StringName) -> void:
	_events.append("removed:%s" % item_id)
	_check(not _inventory.has_item(item_id), "Removed item absent during signal")


func _on_changed() -> void:
	_events.append("changed:%d" % _inventory.get_item_count())


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("[PASS] ", label)
	else:
		_failures += 1
		push_error("[FAIL] " + label)
