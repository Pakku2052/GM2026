extends Resource
class_name ItemData

enum SlotType { WAFFE, RUESTUNG, SCHMUCK }

@export var name: String
@export var slot_type: SlotType
@export var icon: Texture2D
@export var weapon_scene: PackedScene # nur für Waffen
