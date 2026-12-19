class_name InventoryComponent
extends Node

signal item_added(item: ItemData)
signal item_removed(item_id: StringName)
signal inventory_changed()

# Dictionary keys enforce uniqueness and preserve insertion order.
var _items: Dictionary[StringName, ItemData] = {}


func add_item(item: ItemData) -> bool:
	if item == null or String(item.item_id).strip_edges().is_empty():
		return false
	if has_item(item.item_id):
		return false
	_items[item.item_id] = item
	item_added.emit(item)
	inventory_changed.emit()
	return true


func remove_item(item_id: StringName) -> bool:
	if not _items.erase(item_id):
		return false
	item_removed.emit(item_id)
	inventory_changed.emit()
	return true


func has_item(item_id: StringName) -> bool:
	return _items.has(item_id)


func get_item(item_id: StringName) -> ItemData:
	return _items.get(item_id) as ItemData


func get_items() -> Array[ItemData]:
	var snapshot: Array[ItemData] = []
	snapshot.assign(_items.values())
	return snapshot


func get_item_count() -> int:
	return _items.size()


func is_empty() -> bool:
	return _items.is_empty()
