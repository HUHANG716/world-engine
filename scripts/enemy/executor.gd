class_name Executor
extends EnemyBase
## Multi-phase C/D boss: cone sweep, reinforce pack, core lock.

const SWEEPER_SCENE := preload("res://scenes/run/enemies/sweeper.tscn")

var max_hp: float = 1.0
var _phase: int = 1
var _did_reinforce: bool = false
var _cone_windup: float = 0.0
var _cone_forward: Vector2 = Vector2.RIGHT
var _attack_kind_cd: float = 1.0
var _core_lock_cd: float = 2.0
var _dr_timer: float = 0.0  # phase2 damage reduction window
var _cone_poly: Polygon2D


func _ready() -> void:
	emoji = "⚔️"
	attack_range = 36.0
	super._ready()
	mark_boss()
	max_hp = maxf(hp, 1.0)
	_announce(1)


static func phase_for_hp_ratio(ratio: float) -> int:
	if ratio > 0.70:
		return 1
	if ratio > 0.35:
		return 2
	return 3


static func cone_contains(
	origin: Vector2, forward: Vector2, target: Vector2, max_range: float, half_angle: float
) -> bool:
	var to := target - origin
	var d := to.length()
	if d > max_range or d < 0.001:
		return false
	var f := forward.normalized()
	var ang := absf(f.angle_to(to.normalized()))
	return ang <= half_angle


func take_damage(amount: float) -> void:
	if _dr_timer > 0.0:
		amount *= Balance.EXECUTOR_PHASE2_DR
	super.take_damage(amount)
	if hp > 0.0:
		_check_phase_transition()


func _check_phase_transition() -> void:
	var r := hp / max_hp
	var p := phase_for_hp_ratio(r)
	if not _did_reinforce and r <= 0.70:
		_did_reinforce = true
		_start_reinforce()
	if p != _phase:
		_phase = p
		_announce(p)


func _announce(p: int) -> void:
	if not is_inside_tree():
		return
	var hud := get_tree().get_first_node_in_group("hud")
	if hud == null:
		return
	if hud.has_method("set_wave_banner"):
		hud.set_wave_banner("🚨 清除执行官 · 阶段 %d" % p)
	if hud.has_method("show_toast"):
		match p:
			1:
				hud.show_toast("⚔️ 清除执行官 · 扇形扫射", Color(1.0, 0.4, 0.35), 2.0)
			2:
				hud.show_toast("⚔️ 增援协议", Color(1.0, 0.55, 0.3), 1.8)
			3:
				hud.show_toast("⚔️ 核心锁定", Color(1.0, 0.3, 0.35), 2.0)


func _start_reinforce() -> void:
	_dr_timer = 1.8
	_spawn_reinforce_pack()


func _spawn_reinforce_pack() -> void:
	var parent := get_tree().current_scene if is_inside_tree() else null
	if parent == null:
		return
	for i in 5:
		var e: EnemyBase = SWEEPER_SCENE.instantiate() as EnemyBase
		e.setup(
			Balance.SWEEPER_HP * 1.05,
			Balance.SWEEPER_SPEED * 1.05,
			Balance.SWEEPER_DAMAGE * 1.05,
			Balance.SWEEPER_ATTACK_INTERVAL,
			false
		)
		parent.add_child(e)
		e.global_position = global_position + Vector2.RIGHT.rotated(randf() * TAU) * randf_range(40.0, 80.0)


func _physics_process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		velocity = Vector2.ZERO
		return
	if _dr_timer > 0.0:
		_dr_timer -= delta
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	_target_cell = machine.get_nearest_module_cell(global_position, false)
	if _target_cell == Vector2i(999, 999):
		velocity = Vector2.ZERO
		return
	var target_pos := machine.get_world_position_of_cell(_target_cell)
	var to := target_pos - global_position
	var dist := to.length()
	if dist > 90.0:
		velocity = to.normalized() * move_speed
		move_and_slide()
	else:
		velocity = Vector2.ZERO

	if _cone_windup > 0.0:
		_cone_windup -= delta
		_update_cone_vfx(true)
		if _cone_windup <= 0.0:
			_resolve_cone(machine)
			_update_cone_vfx(false)
		return

	_attack_kind_cd -= delta
	if _phase == 3:
		_core_lock_cd -= delta
		if _core_lock_cd <= 0.0:
			_core_lock_cd = Balance.EXECUTOR_CORE_LOCK_INTERVAL
			_do_core_lock()
	if _attack_kind_cd <= 0.0 and dist < Balance.EXECUTOR_CONE_RANGE + 40.0:
		_attack_kind_cd = Balance.EXECUTOR_ATTACK_INTERVAL
		_cone_forward = to.normalized() if dist > 0.01 else Vector2.RIGHT
		_cone_windup = Balance.EXECUTOR_CONE_WINDUP
		_update_cone_vfx(true)


func _find_core_cell(machine: Machine) -> Vector2i:
	for cell in machine.modules.keys():
		var view: ModuleView = machine.modules[cell]
		if view != null and view.def != null and view.def.is_core:
			return cell as Vector2i
	return Vector2i(999, 999)


func _do_core_lock() -> void:
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var core_cell := _find_core_cell(machine)
	if core_cell == Vector2i(999, 999):
		return
	var dmg := Balance.EXECUTOR_CORE_LOCK_DAMAGE
	# Prefer cell damage so shield + last_stand apply (machine.apply_damage_to_cell).
	machine.apply_damage_to_cell(core_cell, dmg)
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast("💀 核心锁定 -%.0f" % dmg, Color(1.0, 0.35, 0.3), 1.0)


func _resolve_cone(machine: Machine) -> void:
	var mult := 0.65 if _phase == 3 else 1.0
	for cell in machine.modules.keys():
		var wp := machine.get_world_position_of_cell(cell)
		if cone_contains(
			global_position, _cone_forward, wp, Balance.EXECUTOR_CONE_RANGE, Balance.EXECUTOR_CONE_HALF_ANGLE
		):
			machine.apply_damage_to_cell(cell, damage * mult)


func _update_cone_vfx(on: bool) -> void:
	if not on:
		if _cone_poly != null:
			_cone_poly.visible = false
		return
	if _cone_poly == null:
		_cone_poly = Polygon2D.new()
		_cone_poly.color = Color(1.0, 0.3, 0.2, 0.35)
		_cone_poly.z_index = -1
		add_child(_cone_poly)
	_cone_poly.visible = true
	var f := _cone_forward
	if f.length_squared() < 0.0001:
		f = Vector2.RIGHT
	else:
		f = f.normalized()
	var r := Balance.EXECUTOR_CONE_RANGE
	var ha := Balance.EXECUTOR_CONE_HALF_ANGLE
	var left := f.rotated(-ha) * r
	var right := f.rotated(ha) * r
	_cone_poly.polygon = PackedVector2Array([Vector2.ZERO, left, right])


func on_elite_or_boss_death() -> void:
	RunState.add_metal(Balance.EXECUTOR_KILL_METAL)
	var hud := get_tree().get_first_node_in_group("hud") if is_inside_tree() else null
	if hud and hud.has_method("show_toast"):
		hud.show_toast("⚔️ 执行官击破 +%d 金属" % Balance.EXECUTOR_KILL_METAL, Color(1.0, 0.85, 0.4), 2.2)
	if hud and hud.has_method("set_wave_banner"):
		hud.set_wave_banner("")
