class_name EquippableItem
extends Resource
## Reusable equippable tool/item definition for any Safety First case level.
## Add new items by creating a .tres resource or instantiating EquippableItem in a level.

@export var id: StringName = &"hands"
@export var display_name: String = "Hands"
@export var icon: Texture2D
@export var unlocked_by_default: bool = true
@export var opens_overlay: bool = false
@export var hold_node_path: NodePath = NodePath("")
@export_multiline var description: String = ""
