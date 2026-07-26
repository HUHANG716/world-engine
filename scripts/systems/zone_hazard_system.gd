class_name ZoneHazardSystem
extends Node
## Spatial toxin pads (zone C): slow + energy drain. No HP damage.


func _ready() -> void:
	add_to_group("zone_hazard_system")


func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine == null:
		return
	var info := query_at(machine.global_position)
	var eps := float(info.get("energy_per_sec", 0.0))
	if eps <= 0.0:
		return
	_drain_energy(eps * delta)


func _drain_energy(amount: float) -> void:
	if amount <= 0.0:
		return
	var ert := get_tree().get_first_node_in_group("energy_runtime") as EnergyRuntime
	if ert:
		ert.force_drain(amount)
		return
	RunState.energy = maxf(0.0, RunState.energy - amount)
	RunState.energy_changed.emit(RunState.energy, RunState.energy_cap)


## Public snapshot for HUD / movement.
## keys: dps (always 0), energy_per_sec, move_mult, in_toxin, kind, zone_id, level, label
func query_at(pos: Vector2) -> Dictionary:
	var zone_id := _zone_at(pos)
	var esc := AmbientSpawnLogic.run_escalation()
	var active := _active_zone_id()

	var in_toxin := _in_toxin_pad(pos, zone_id, active, esc)
	var surface := WorldMap.surface_kind_at(pos, in_toxin)
	var surface_txt := WorldMap.surface_label(surface, zone_id)

	if in_toxin:
		var fx := effects_for_escalation(esc)
		var eps := float(fx["energy_per_sec"])
		var mm := float(fx["move_mult"])
		return {
			"dps": 0.0,
			"energy_per_sec": eps,
			"move_mult": mm,
			"in_toxin": true,
			"kind": "toxin",
			"surface": surface,
			"surface_label": surface_txt,
			"zone_id": zone_id,
			"active_beacon": active,
			"escalation": esc,
			"level": level_for_energy(eps),
			"label": "污染垫",
			"effect_summary": "速×%.0f%% ⚡%.1f/s" % [mm * 100.0, eps],
		}

	return {
		"dps": 0.0,
		"energy_per_sec": 0.0,
		"move_mult": 1.0,
		"in_toxin": false,
		"kind": "none",
		"surface": surface,
		"surface_label": surface_txt,
		"zone_id": zone_id,
		"active_beacon": active,
		"escalation": esc,
		"level": "无",
		"label": "安全",
		"effect_summary": "无机制",
	}


static func effects_for_escalation(esc: float) -> Dictionary:
	var e := clampf(esc, 0.0, 1.0)
	return {
		"dps": 0.0,
		"move_mult": maxf(0.48, Balance.TOXIN_MOVE_MULT - e * 0.08),
		"energy_per_sec": Balance.TOXIN_ENERGY_PER_SEC * (1.0 + e * 0.55),
	}


static func level_for_energy(energy_per_sec: float) -> String:
	if energy_per_sec <= 0.0:
		return "无"
	if energy_per_sec < 12.0:
		return "轻"
	if energy_per_sec < 18.0:
		return "中"
	return "重"


## Back-compat alias used by older call sites / tests.
static func level_for_dps(dps: float) -> String:
	return level_for_energy(dps)


func _in_toxin_pad(pos: Vector2, zone_id: String, active: String, esc: float) -> bool:
	var map := get_tree().get_first_node_in_group("world_map") as WorldMap
	if map == null:
		return false
	var pad := 0.0
	if zone_id == "c":
		pad = 40.0 + esc * 140.0
		if active == "c":
			pad += esc * 80.0
	for r in map.get_toxin_rects():
		var grown := Rect2(r.position - Vector2(pad, pad), r.size + Vector2(pad * 2.0, pad * 2.0))
		if grown.has_point(pos):
			return true
	return false


func _active_zone_id() -> String:
	var bs := get_tree().get_first_node_in_group("beacon_system") as BeaconSystem
	if bs == null:
		return ""
	return bs.get_logic().active_id


func _zone_at(pos: Vector2) -> String:
	return AmbientSpawnLogic.zone_at(pos)
