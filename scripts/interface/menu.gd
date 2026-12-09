extends Node
## Context menu is owned by GameManager. This scene exists as an entry point.


func _ready() -> void:
	GameManager.open_context_menu()
	queue_free()
