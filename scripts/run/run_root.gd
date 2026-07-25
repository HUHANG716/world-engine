extends Node2D

func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	RunState.elapsed += delta
