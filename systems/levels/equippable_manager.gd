class_name EquippableManager
extends Node
## Reusable per-level hotbar / equippable inventory manager.
## Manages unlockable tools: Hands, Inspection Camera, Office Documents Folder,
## Fire Extinguisher, or any custom EquippableItem added by future cases.

signal equipped_changed(item_id: StringName)
signal inventory_changed(unlocked_ids: Array[StringName])

var _items: Dictionary = {}        # StringName -> EquippableItem
var _order: Array[StringName] = []
var _unlocked: Dictionary = {}     # StringName -> bool
var active_id: StringName = &"hands"


func register_item(item: EquippableItem) -> void:
	if item == null or item.id.is_empty():
		return
	_items[item.id] = item
	if not _order.has(item.id):
		_order.append(item.id)
	_unlocked[item.id] = item.unlocked_by_default


func register_defaults() -> void:
	var specs := [
		[&"hands", "Hands", true, false, "Inspect surroundings and interact with equipment."],
		[&"camera", "Camera", true, false, "Photograph site hazards for HIRAC documentation."],
		[&"documents", "Site Files", false, true, "Site Office compliance binder: Daily Log, Unit Certificate, and Work Permit."],
		[&"extinguisher", "Extinguisher", false, false, "Portable ABC dry-chemical fire extinguisher for T-PASS response."],
	]
	for spec in specs:
		var item := EquippableItem.new()
		item.id = spec[0]
		item.display_name = spec[1]
		item.unlocked_by_default = spec[2]
		item.opens_overlay = spec[3]
		item.description = spec[4]
		register_item(item)
	active_id = &"hands"


func unlock_item(item_id: StringName, auto_equip: bool = false) -> void:
	if not _items.has(item_id):
		return
	var changed := not bool(_unlocked.get(item_id, false))
	_unlocked[item_id] = true
	if changed:
		inventory_changed.emit(unlocked_ids())
	if auto_equip:
		equip(item_id)


func lock_item(item_id: StringName) -> void:
	if not _items.has(item_id):
		return
	var changed := bool(_unlocked.get(item_id, false))
	_unlocked[item_id] = false
	if active_id == item_id:
		equip(&"hands")
	if changed:
		inventory_changed.emit(unlocked_ids())


func is_unlocked(item_id: StringName) -> bool:
	return bool(_unlocked.get(item_id, false))


func unlocked_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id in _order:
		if bool(_unlocked.get(id, false)):
			result.append(id)
	return result


func get_item(item_id: StringName) -> EquippableItem:
	return _items.get(item_id, null) as EquippableItem


func equip(item_id: StringName) -> bool:
	if not is_unlocked(item_id):
		return false
	if active_id == item_id:
		var item := get_item(item_id)
		if item != null and item.opens_overlay:
			equipped_changed.emit(active_id)
		return true
	active_id = item_id
	equipped_changed.emit(active_id)
	return true
