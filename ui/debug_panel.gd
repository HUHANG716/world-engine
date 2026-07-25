extends CanvasLayer

const SWEEPER := preload("res://scenes/run/enemies/sweeper.tscn")
const CUTTER := preload("res://scenes/run/enemies/cutter.tscn")

@onready var _panel: PanelContainer = $Panel
@onready var _enemy_count: Label = $Panel/Margin/VBox/EnemyCount


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	if _panel:
		_panel.visible = true
	_wire_buttons()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			visible = not visible
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not visible or _enemy_count == null:
		return
	var n := get_tree().get_nodes_in_group("enemies").size()
	_enemy_count.text = "当前敌人: %d" % n


func _wire_buttons() -> void:
	_bind("BtnSweeper", _on_spawn_sweeper)
	_bind("BtnCutter", _on_spawn_cutter)
	_bind("BtnSwarm", _on_spawn_swarm)
	_bind("BtnClearEnemies", _on_clear_enemies)
	_bind("BtnMetal", _on_add_metal)
	_bind("BtnEnergy", _on_fill_energy)
	_bind("BtnRepair70", _on_repair_70)
	_bind("BtnRepair100", _on_repair_100)
	_bind("BtnForceWave", _on_force_wave)
	_bind("BtnGodCore", _on_god_core)


func _bind(name: String, cb: Callable) -> void:
	var path := "Panel/Margin/VBox/%s" % name
	var btn := get_node_or_null(path) as Button
	if btn:
		btn.pressed.connect(cb)


func _spawn_parent() -> Node:
	var scene := get_tree().current_scene
	if scene:
		return scene
	return get_parent().get_parent()


func _machine_pos() -> Vector2:
	var m := get_tree().get_first_node_in_group("machine") as Node2D
	if m:
		return m.global_position
	return Vector2.ZERO


func _spawn_enemy(scene: PackedScene, offset: Vector2, hp: float, speed: float, dmg: float, interval: float, prefer_legs: bool) -> void:
	var parent := _spawn_parent()
	if parent == null:
		return
	var e = scene.instantiate()
	parent.add_child(e)
	e.global_position = _machine_pos() + offset
	if e.has_method("setup"):
		e.setup(hp, speed, dmg, interval, prefer_legs)


func _on_spawn_sweeper() -> void:
	_spawn_enemy(SWEEPER, Vector2(180, 0), Balance.SWEEPER_HP, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE, Balance.SWEEPER_ATTACK_INTERVAL, false)


func _on_spawn_cutter() -> void:
	_spawn_enemy(CUTTER, Vector2(0, -180), Balance.CUTTER_HP, Balance.CUTTER_SPEED, Balance.CUTTER_DAMAGE, Balance.CUTTER_ATTACK_INTERVAL, true)


func _on_spawn_swarm() -> void:
	var offsets := [
		Vector2(200, 0), Vector2(-200, 0), Vector2(0, 200), Vector2(0, -200),
		Vector2(160, 160), Vector2(-160, 160), Vector2(160, -160), Vector2(-160, -160),
	]
	for i in offsets.size():
		_spawn_enemy(SWEEPER, offsets[i], Balance.SWEEPER_HP, Balance.SWEEPER_SPEED, Balance.SWEEPER_DAMAGE, Balance.SWEEPER_ATTACK_INTERVAL, false)
	_spawn_enemy(CUTTER, Vector2(220, -220), Balance.CUTTER_HP, Balance.CUTTER_SPEED, Balance.CUTTER_DAMAGE, Balance.CUTTER_ATTACK_INTERVAL, true)


func _on_clear_enemies() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.queue_free()


func _on_add_metal() -> void:
	RunState.add_metal(100)


func _on_fill_energy() -> void:
	RunState.energy = RunState.energy_cap
	RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)


func _on_repair_70() -> void:
	RunState.repair = maxf(RunState.repair, Balance.WAVE_REPAIR_THRESHOLD)
	RunState.repair_changed.emit(RunState.repair)


func _on_repair_100() -> void:
	RunState.repair = 100.0
	RunState.repair_changed.emit(RunState.repair)


func _on_force_wave() -> void:
	var ws := get_tree().get_first_node_in_group("wave_system")
	if ws and ws.has_method("debug_force_prepare"):
		ws.debug_force_prepare()
	else:
		_on_repair_70()


func _on_god_core() -> void:
	RunState.core_hp = RunState.core_hp_max
	RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)
