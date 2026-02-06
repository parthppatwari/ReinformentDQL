extends Area2D

@onready var game_manager: Node = %GameManager


var coin_count = 0

func _on_body_entered(body: Node2D) -> void:
	game_manager.add_coin()
	queue_free()
