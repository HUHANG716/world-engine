extends Node

func _ready() -> void:
	RunState.reset()
	get_tree().change_scene_to_file.call_deferred("res://scenes/run/run.tscn")
