# Expedition Rooms & Checkpoints Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the main run's free-roaming corridor map with a playable three-segment expedition made of compact objective rooms, readable route choices, safe preparation, and checkpoint insurance.

**Architecture:** Keep the existing `Machine`, energy, turret, enemy, buff, reward, and GUT foundations. Add one pure `ExpeditionLogic` for deterministic route/reward data and one scene-level `ExpeditionSystem` for transitions; run the existing `WaveSystem` in an explicit encounter mode and reuse `Wasteland` as the bounded room. `RunState` owns transient expedition state while `MetaProgress` receives insured Scrap Core and the checkpoint day immediately.

**Tech Stack:** Godot 4.3+ (validated locally on 4.7.1), GDScript, existing GUT 9.7.1

**Spec:** `docs/superpowers/specs/2026-07-26-home-expedition-colony-design.md`

## Global Constraints

- This plan is vertical slice 1 only: expedition rooms, objectives, route information, rewards, checkpoint insurance, retreat, and defeat.
- Persistent-machine, home-survival, facilities/jobs, and specialist/migration work each get a separate implementation plan after this slice is playtested.
- A full expedition has three segments with room counts `[2, 3, 1]`; the final room is the Executor boss.
- Route cards reveal exactly objective type, major threat, and reward category. Exact amount or protocol is revealed only after victory.
- Initial reward categories are run metal, run protocol, and home supplies represented by existing Scrap Core. Temporary modules, food, medicine, blueprints, and survivors are outside this slice.
- Completing a segment immediately insures its Scrap Core and increments `MetaProgress.home_day` once. Defeat never rolls those values back.
- Home/workshop idle time, route-choice time, preparation time, and application shutdown do not advance the day.
- Building, dismantling, and module repair are allowed only in `PREPARE`; combat cannot be paused to build.
- `Wasteland` becomes the main compact room. Keep `WorldMap`, corridor assets, and their standalone tests as historical prototype code; do not delete them.
- Reuse existing enemy scenes, `WaveLogic` profiles, buffs, `RewardPanel`, and module systems. Add no dependency.
- Preserve the existing `scrap_core`, `unlocked`, and `upgrade_levels` JSON fields. New fields load with defaults through `Dictionary.get`.
- Baseline before implementation: 164 tests and 897 assertions pass.
- Full test command:

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

- Godot APIs used here are supported by the stable `FileAccess` and `SceneTree` interfaces:
  - <https://docs.godotengine.org/en/stable/classes/class_fileaccess.html>
  - <https://docs.godotengine.org/en/stable/classes/class_scenetree.html>

---

## File Map

### Create

| Path | Responsibility |
|---|---|
| `scripts/systems/expedition_logic.gd` | Pure room counts, route cards, threat profiles, and exact reward reveal |
| `scripts/systems/expedition_system.gd` | Route → prepare → combat → reward → checkpoint transitions |
| `tests/unit/test_expedition_logic.gd` | Route disclosure, room layout, deterministic reward checks |
| `tests/unit/test_expedition_state.gd` | Run cargo, insurance, outcome, and day-result checks |
| `tests/unit/test_expedition_flow.gd` | Main run scene and orchestration smoke checks |

### Modify

| Path | Responsibility |
|---|---|
| `autoload/run_state.gd` | Expedition phase, position, cargo, outcome, and compatibility signals |
| `autoload/meta_progress.gd` | Persist `home_day`; apply a checkpoint result to meta values in one method |
| `scripts/systems/meta_logic.gd` | Pure checkpoint result math |
| `scripts/systems/wave_logic.gd` | Survival pulse schedule while retaining existing profile helpers |
| `scripts/systems/wave_system.gd` | Explicit callable expedition encounter mode; keep legacy beacon mode unused |
| `scripts/systems/repair_system.gd` | Repair the compact room's `RepairPoint` during repair encounters |
| `scripts/systems/reward_system.gd` | Callable protocol offer with completion signal |
| `scripts/systems/build_system.gd` | Enforce safe-phase building and click-to-repair |
| `scripts/machine/machine.gd` | Enforce safe mutations and repair damaged modules with run metal |
| `scripts/world/wasteland.gd` | Reusable compact room preparation and repair-target visibility |
| `scenes/run/run.tscn` | Main run uses `Wasteland` + `ExpeditionSystem`, not `WorldMap`/beacons |
| `ui/reward_panel.gd` | Generic action cards used by routes, loot reveal, and checkpoints |
| `ui/result_modal.gd` | Distinguish retreat, victory, and defeat without re-granting insured loot |
| `ui/hud.gd` | Expedition position, objective, progress, and safe-preparation prompt |
| `ui/hud.tscn` | Hide retired world minimap in the main run |
| `ui/build_panel.tscn` | Explain left-click repair in safe preparation |
| `ui/workshop.gd` | Show home day and initialize the expedition seed |
| `tests/unit/test_machine.gd` | Safe-phase mutation and module-repair coverage |
| `tests/unit/test_build_system.gd` | Build permission coverage |
| `tests/unit/test_damage_and_result.gd` | Three outcome titles and no duplicate payout |
| `tests/unit/test_reward_pick.gd` | Generic action rendering and callable protocol offer |
| `tests/unit/test_repair_system.gd` | Compact repair-target progress |
| `tests/unit/test_wasteland.gd` | Room preparation and main scene assertions |
| `tests/unit/test_world_map.gd` | Remove only the assertion that the retired map is the main run |
| `README.md` | Replace corridor-map main-loop instructions with the expedition slice |

---

### Task 1: Pure Expedition Route and Reward Logic

**Files:**
- Create: `scripts/systems/expedition_logic.gd`
- Create: `tests/unit/test_expedition_logic.gd`

**Interfaces:**
- Produces: `ExpeditionLogic.rooms_in_segment(segment_index: int) -> int`
- Produces: `ExpeditionLogic.is_segment_end(segment_index: int, room_index: int) -> bool`
- Produces: `ExpeditionLogic.is_final_room(segment_index: int, room_index: int) -> bool`
- Produces: `ExpeditionLogic.route_options(segment_index: int, room_index: int, run_seed: int) -> Array[Dictionary]`
- Produces: `ExpeditionLogic.public_card(encounter: Dictionary) -> Dictionary`
- Produces: `ExpeditionLogic.reward_for(encounter: Dictionary) -> Dictionary`

- [ ] **Step 1: Write the failing tests**

```gdscript
# tests/unit/test_expedition_logic.gd
extends GutTest


func test_room_counts_and_final_boss() -> void:
	assert_eq(ExpeditionLogic.rooms_in_segment(0), 2)
	assert_eq(ExpeditionLogic.rooms_in_segment(1), 3)
	assert_eq(ExpeditionLogic.rooms_in_segment(2), 1)
	assert_true(ExpeditionLogic.is_final_room(2, 0))
	assert_false(ExpeditionLogic.is_final_room(1, 2))


func test_normal_room_has_two_distinct_route_cards() -> void:
	var options := ExpeditionLogic.route_options(0, 0, 42)
	assert_eq(options.size(), 2)
	assert_ne(options[0]["objective_id"], options[1]["objective_id"])
	for option in options:
		var card := ExpeditionLogic.public_card(option)
		assert_true(card.has("id"))
		assert_true(card.has("text"))
		assert_false(card.has("amount"))
		assert_false(card.has("reward_kind"))
		assert_string_contains(str(card["text"]), "｜")


func test_final_room_is_single_executor_route() -> void:
	var options := ExpeditionLogic.route_options(2, 0, 42)
	assert_eq(options.size(), 1)
	assert_eq(options[0]["profile_id"], &"d")
	assert_eq(options[0]["objective_id"], &"purge")
	assert_string_contains(str(ExpeditionLogic.public_card(options[0])["text"]), "执行者")


func test_exact_reward_is_hidden_but_deterministic() -> void:
	var encounter := ExpeditionLogic.route_options(1, 1, 99)[0]
	var first := ExpeditionLogic.reward_for(encounter)
	var second := ExpeditionLogic.reward_for(encounter)
	assert_eq(first, second)
	assert_true(first.has("kind"))
	assert_true(first.has("label"))
	if first["kind"] != &"protocol":
		assert_gt(int(first["amount"]), 0)
```

- [ ] **Step 2: Run the focused test and verify failure**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_expedition_logic -gexit
```

Expected: parse failure because `ExpeditionLogic` does not exist.

- [ ] **Step 3: Add the minimal pure implementation**

```gdscript
# scripts/systems/expedition_logic.gd
class_name ExpeditionLogic
extends RefCounted

const ROOMS_PER_SEGMENT: Array[int] = [2, 3, 1]
const OBJECTIVES: Array[StringName] = [&"purge", &"repair", &"survive"]
const REWARDS: Array[StringName] = [&"metal", &"protocol", &"scrap_core"]
const PROFILE_BY_SEGMENT: Array = [
	[&"a", &"b"],
	[&"b", &"c"],
	[&"d"],
]

const OBJECTIVE_LABELS := {
	&"purge": "肃清任务",
	&"repair": "修复任务",
	&"survive": "存活任务",
}
const THREAT_LABELS := {
	&"a": "正面清扫群",
	&"b": "双波冲锋与静默者",
	&"c": "多波吸能者与召集者",
	&"d": "执行者 Boss",
}
const REWARD_LABELS := {
	&"metal": "局内金属",
	&"protocol": "局内协议",
	&"scrap_core": "家园物资",
}


static func rooms_in_segment(segment_index: int) -> int:
	if segment_index < 0 or segment_index >= ROOMS_PER_SEGMENT.size():
		return 0
	return ROOMS_PER_SEGMENT[segment_index]


static func is_segment_end(segment_index: int, room_index: int) -> bool:
	return rooms_in_segment(segment_index) > 0 and room_index == rooms_in_segment(segment_index) - 1


static func is_final_room(segment_index: int, room_index: int) -> bool:
	return segment_index == ROOMS_PER_SEGMENT.size() - 1 and is_segment_end(segment_index, room_index)


static func route_options(segment_index: int, room_index: int, run_seed: int) -> Array[Dictionary]:
	if is_final_room(segment_index, room_index):
		return [_make_encounter(segment_index, room_index, 0, &"purge", &"d", &"scrap_core", run_seed)]
	var profiles: Array = PROFILE_BY_SEGMENT[clampi(segment_index, 0, PROFILE_BY_SEGMENT.size() - 1)]
	var out: Array[Dictionary] = []
	for slot in 2:
		var objective: StringName = OBJECTIVES[posmod(run_seed + segment_index * 2 + room_index + slot, OBJECTIVES.size())]
		var reward_seed := floori(float(run_seed) / 3.0)
		var reward: StringName = REWARDS[posmod(reward_seed + segment_index + room_index * 2 + slot, REWARDS.size())]
		var profile: StringName = profiles[slot % profiles.size()]
		out.append(_make_encounter(segment_index, room_index, slot, objective, profile, reward, run_seed))
	return out


static func public_card(encounter: Dictionary) -> Dictionary:
	return {
		"id": StringName("route_%d" % int(encounter["route_slot"])),
		"text": "%s｜%s｜%s" % [
			str(encounter["objective_label"]),
			str(encounter["threat_label"]),
			str(encounter["reward_category_label"]),
		],
	}


static func reward_for(encounter: Dictionary) -> Dictionary:
	var kind: StringName = encounter["reward_kind"]
	var segment := int(encounter["segment_index"])
	var room := int(encounter["room_index"])
	var salt := posmod(int(encounter["run_seed"]) + segment * 11 + room * 5, 3)
	match kind:
		&"metal":
			var metal := 20 + segment * 8 + room * 4 + salt * 3
			return {"kind": kind, "amount": metal, "label": "局内金属 +%d" % metal}
		&"scrap_core":
			var scrap := 2 + segment + salt
			return {"kind": kind, "amount": scrap, "label": "废料核心 ×%d" % scrap}
		_:
			return {"kind": &"protocol", "amount": 0, "label": "三选一局内协议"}


static func _make_encounter(
	segment_index: int,
	room_index: int,
	route_slot: int,
	objective_id: StringName,
	profile_id: StringName,
	reward_kind: StringName,
	run_seed: int
) -> Dictionary:
	return {
		"segment_index": segment_index,
		"room_index": room_index,
		"route_slot": route_slot,
		"objective_id": objective_id,
		"objective_label": OBJECTIVE_LABELS[objective_id],
		"profile_id": profile_id,
		"threat_label": THREAT_LABELS[profile_id],
		"reward_kind": reward_kind,
		"reward_category_label": REWARD_LABELS[reward_kind],
		"survive_seconds": 30.0,
		"run_seed": run_seed,
	}
```

- [ ] **Step 4: Run the focused test and verify pass**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_expedition_logic -gexit
```

Expected: all `test_expedition_logic` cases pass.

- [ ] **Step 5: Commit**

```bash
git add scripts/systems/expedition_logic.gd tests/unit/test_expedition_logic.gd
git commit -m "feat: add deterministic expedition route logic"
```

---

### Task 2: Expedition State, Cargo Insurance, and Home Day

**Files:**
- Modify: `autoload/run_state.gd`
- Modify: `autoload/meta_progress.gd`
- Modify: `scripts/systems/meta_logic.gd`
- Create: `tests/unit/test_expedition_state.gd`
- Modify: `tests/unit/test_meta_logic.gd`

**Interfaces:**
- Produces: `RunState.Outcome { NONE, RETREATED, VICTORY, DEFEAT }`
- Produces: `RunState.ExpeditionPhase { ROUTE, PREPARE, COMBAT, REWARD, CHECKPOINT, COMPLETE }`
- Produces: `RunState.begin_expedition(seed: int) -> void`
- Produces: `RunState.set_expedition_phase(next_phase: int) -> void`
- Produces: `RunState.can_build() -> bool`
- Produces: `RunState.add_uninsured_scrap(amount: int) -> void`
- Produces: `RunState.insure_current_segment() -> int`
- Produces: `RunState.finish_expedition(next_outcome: int) -> void`
- Produces: `MetaLogic.checkpoint_result(scrap_core: int, home_day: int, insured_amount: int) -> Dictionary`
- Produces: `MetaProgress.settle_checkpoint(insured_amount: int) -> void`

- [ ] **Step 1: Write state and checkpoint tests**

```gdscript
# tests/unit/test_expedition_state.gd
extends GutTest


func before_each() -> void:
	RunState.reset()
	RunState.begin_expedition(77)


func test_build_only_allowed_during_prepare() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(RunState.can_build())
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	assert_false(RunState.can_build())
	RunState.set_expedition_phase(RunState.ExpeditionPhase.CHECKPOINT)
	assert_false(RunState.can_build())


func test_checkpoint_moves_only_current_segment_cargo() -> void:
	RunState.add_uninsured_scrap(5)
	var secured := RunState.insure_current_segment()
	assert_eq(secured, 5)
	assert_eq(RunState.uninsured_scrap_core, 0)
	assert_eq(RunState.insured_scrap_core, 5)
	RunState.add_uninsured_scrap(3)
	assert_eq(RunState.uninsured_scrap_core, 3)
	assert_eq(RunState.insured_scrap_core, 5)


func test_defeat_discards_only_uninsured_cargo() -> void:
	RunState.add_uninsured_scrap(5)
	RunState.insure_current_segment()
	RunState.add_uninsured_scrap(3)
	RunState.finish_expedition(RunState.Outcome.DEFEAT)
	assert_eq(RunState.insured_scrap_core, 5)
	assert_eq(RunState.uninsured_scrap_core, 0)
	assert_eq(RunState.lost_scrap_core, 3)
	assert_eq(RunState.outcome, RunState.Outcome.DEFEAT)
```

Append to `tests/unit/test_meta_logic.gd`:

```gdscript
func test_checkpoint_result_adds_insured_scrap_and_one_day() -> void:
	var result := MetaLogic.checkpoint_result(12, 4, 3)
	assert_eq(result, {"scrap_core": 15, "home_day": 5})


func test_checkpoint_result_rejects_negative_insurance() -> void:
	var result := MetaLogic.checkpoint_result(12, 4, -9)
	assert_eq(result, {"scrap_core": 12, "home_day": 5})
```

- [ ] **Step 2: Run focused tests and verify failure**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_expedition_state -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_meta_logic -gexit
```

Expected: missing expedition fields and `checkpoint_result`.

- [ ] **Step 3: Extend `RunState` without breaking the historical bool signal**

Add near the top of `autoload/run_state.gd`:

```gdscript
signal expedition_phase_changed(value: int)
signal expedition_ended(outcome: int)

enum Outcome { NONE, RETREATED, VICTORY, DEFEAT }
enum ExpeditionPhase { ROUTE, PREPARE, COMBAT, REWARD, CHECKPOINT, COMPLETE }

var outcome: int = Outcome.NONE
var expedition_phase: int = ExpeditionPhase.ROUTE
var segment_index: int = 0
var room_index: int = 0
var run_seed: int = -1
var current_encounter: Dictionary = {}
var uninsured_scrap_core: int = 0
var insured_scrap_core: int = 0
var lost_scrap_core: int = 0
var home_days_advanced: int = 0
```

Add these resets inside `reset()` before emitting resource signals:

```gdscript
	outcome = Outcome.NONE
	expedition_phase = ExpeditionPhase.ROUTE
	segment_index = 0
	room_index = 0
	run_seed = -1
	current_encounter.clear()
	uninsured_scrap_core = 0
	insured_scrap_core = 0
	lost_scrap_core = 0
	home_days_advanced = 0
```

Add the new methods:

```gdscript
func begin_expedition(seed: int) -> void:
	run_seed = seed
	segment_index = 0
	room_index = 0
	current_encounter.clear()
	set_expedition_phase(ExpeditionPhase.ROUTE)


func set_expedition_phase(next_phase: int) -> void:
	expedition_phase = next_phase
	expedition_phase_changed.emit(expedition_phase)


func can_build() -> bool:
	return not run_over and expedition_phase == ExpeditionPhase.PREPARE


func add_uninsured_scrap(amount: int) -> void:
	uninsured_scrap_core += maxi(0, amount)


func insure_current_segment() -> int:
	var secured := uninsured_scrap_core
	uninsured_scrap_core = 0
	insured_scrap_core += secured
	return secured


func discard_uninsured_scrap() -> int:
	lost_scrap_core = uninsured_scrap_core
	uninsured_scrap_core = 0
	return lost_scrap_core


func finish_expedition(next_outcome: int) -> void:
	if run_over:
		return
	if next_outcome == Outcome.DEFEAT:
		discard_uninsured_scrap()
	outcome = next_outcome
	run_over = true
	set_expedition_phase(ExpeditionPhase.COMPLETE)
	expedition_ended.emit(outcome)
	run_ended.emit(outcome == Outcome.VICTORY)
```

Replace the body of the existing compatibility method:

```gdscript
func end_run(won: bool) -> void:
	finish_expedition(Outcome.VICTORY if won else Outcome.DEFEAT)
```

- [ ] **Step 4: Add pure checkpoint math and persist `home_day`**

Append to `scripts/systems/meta_logic.gd`:

```gdscript
static func checkpoint_result(current_scrap: int, current_day: int, insured_amount: int) -> Dictionary:
	return {
		"scrap_core": current_scrap + maxi(0, insured_amount),
		"home_day": current_day + 1,
	}
```

Add to `autoload/meta_progress.gd` state:

```gdscript
var home_day: int = 0
```

Add to `load_save()` after existing fields:

```gdscript
	home_day = maxi(0, int(data.get("home_day", 0)))
```

Add to the dictionary in `save()`:

```gdscript
		"home_day": home_day,
```

Add:

```gdscript
func settle_checkpoint(insured_amount: int) -> void:
	var result := MetaLogic.checkpoint_result(scrap_core, home_day, insured_amount)
	scrap_core = int(result["scrap_core"])
	home_day = int(result["home_day"])
	save()
```

- [ ] **Step 5: Run focused tests and the existing result tests**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_expedition_state -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_meta_logic -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_damage_and_result -gexit
```

Expected: all pass; the existing `run_ended(bool)` behavior remains compatible.

- [ ] **Step 6: Commit**

```bash
git add autoload/run_state.gd autoload/meta_progress.gd scripts/systems/meta_logic.gd tests/unit/test_expedition_state.gd tests/unit/test_meta_logic.gd
git commit -m "feat: track expedition cargo checkpoints and home day"
```

---

### Task 3: Reuse RewardPanel as the Generic Choice Surface

**Files:**
- Modify: `ui/reward_panel.gd`
- Modify: `scripts/systems/reward_system.gd`
- Modify: `tests/unit/test_reward_pick.gd`

**Interfaces:**
- Produces: `RewardPanel.show_actions(title_text: String, hint_text: String, actions: Array[Dictionary]) -> void`
- Produces: `RewardPanel.choice_made(id: StringName)`
- Produces: `RewardSystem.offer_protocol() -> bool`
- Produces: `RewardSystem.offer_finished`
- Keeps: legacy beacon-triggered `_process()` behavior until Task 6 removes those nodes from the main run

- [ ] **Step 1: Add a failing generic-action rendering test**

Append to `tests/unit/test_reward_pick.gd`:

```gdscript
func test_reward_panel_renders_generic_actions() -> void:
	var panel := preload("res://ui/reward_panel.tscn").instantiate()
	add_child_autofree(panel)
	await get_tree().process_frame
	panel.show_actions("选择路线", "只展示情报", [
		{"id": &"route_0", "label": "肃清｜正面清扫群｜局内金属"},
		{"id": &"route_1", "label": "修复｜双波冲锋｜家园物资"},
	])
	assert_true(panel.visible)
	assert_eq(panel.get_node("Center/Panel/Margin/VBox/Title").text, "选择路线")
	assert_true(panel.get_node("Center/Panel/Margin/VBox/Choices/Btn0").visible)
	assert_true(panel.get_node("Center/Panel/Margin/VBox/Choices/Btn1").visible)
	assert_false(panel.get_node("Center/Panel/Margin/VBox/Choices/Btn2").visible)
```

- [ ] **Step 2: Run and verify failure**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_reward_pick -gexit
```

Expected: missing `show_actions`.

- [ ] **Step 3: Generalize the panel and make button clicks side-effect free**

Add to `ui/reward_panel.gd`:

```gdscript
func show_actions(title_text: String, hint_text: String, actions: Array[Dictionary]) -> void:
	visible = true
	_title.text = title_text
	var hint := get_node_or_null("Center/Panel/Margin/VBox/Hint") as Label
	if hint:
		hint.text = hint_text
	for i in _buttons.size():
		var button := _buttons[i]
		if i < actions.size():
			var action: Dictionary = actions[i]
			button.text = str(action["label"])
			button.set_meta("choice_id", StringName(action["id"]))
			button.visible = true
			button.disabled = false
		else:
			button.set_meta("choice_id", &"")
			button.visible = false
```

Replace `show_buff_choices()` with a thin formatter:

```gdscript
func show_buff_choices(defs: Array[BuffDef]) -> void:
	var actions: Array[Dictionary] = []
	for def in defs:
		var rare_names: Array[String] = ["普通", "稀有", "史诗"]
		var rare := rare_names[clampi(int(def.rarity), 0, 2)]
		var icon := def.emoji if def.emoji != "" else "✨"
		actions.append({
			"id": def.id,
			"label": "%s %s（%s）\n%s" % [icon, def.display_name, rare, def.description],
		})
	show_actions("战后协议 · 选择一项强化", "选择一项战斗强化（立即生效）", actions)
```

Replace `_on_btn()` so the panel only emits:

```gdscript
func _on_btn(index: int) -> void:
	if index < 0 or index >= _buttons.size():
		return
	var id: StringName = _buttons[index].get_meta("choice_id", &"") as StringName
	if id != &"":
		choice_made.emit(id)
```

Replace `hide_panel()` and delete the unused legacy `show_choices()` method:

```gdscript
func hide_panel() -> void:
	visible = false
	for button in _buttons:
		button.visible = false
		button.set_meta("choice_id", &"")
```

- [ ] **Step 4: Add callable manual mode to RewardSystem**

Add:

```gdscript
signal offer_finished

var _manual_offer: bool = false
```

In `_ready()`:

```gdscript
	call_deferred("_connect_panel")
```

Add:

```gdscript
func _connect_panel() -> void:
	var panel := _reward_panel()
	if panel and not panel.choice_made.is_connected(_on_panel_choice):
		panel.choice_made.connect(_on_panel_choice)


func offer_protocol() -> bool:
	if _showing:
		return false
	_open_pick(true)
	return true


func _on_panel_choice(id: StringName) -> void:
	if _showing:
		choose(id)
```

Change the legacy polling call to `_open_pick(false)`, give `_open_pick` the flag, and branch after applying a choice:

```gdscript
func _open_pick(manual: bool = false) -> void:
	_showing = true
	_manual_offer = manual
	get_tree().paused = true
	var entries := RunBuffs.load_pool_entries()
	var ids := BuffOfferLogic.pick_three(entries)
	var defs: Array[BuffDef] = []
	for id in ids:
		var def := RunBuffs.get_def(id)
		if def:
			defs.append(def)
	var panel := _reward_panel()
	if panel:
		panel.show_buff_choices(defs)


func choose(id: StringName) -> void:
	if not _showing:
		return
	_showing = false
	var was_manual := _manual_offer
	_manual_offer = false
	var def := RunBuffs.get_def(id)
	if def:
		RunBuffs.apply_buff_def(def)
		var hud := get_tree().get_first_node_in_group("hud")
		if hud and hud.has_method("show_toast"):
			var icon := def.emoji if def.emoji != "" else "✨"
			hud.show_toast("%s 获得：%s" % [icon, def.display_name], Color(0.85, 1.0, 0.55), 1.8)
	var panel := _reward_panel()
	if panel and panel.has_method("hide_panel"):
		panel.hide_panel()
	get_tree().paused = false
	if was_manual:
		offer_finished.emit()
	else:
		_finish_reward()
```

- [ ] **Step 5: Run reward and beacon compatibility tests**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_reward_pick -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_beacon -gexit
```

Expected: all pass.

- [ ] **Step 6: Commit**

```bash
git add ui/reward_panel.gd scripts/systems/reward_system.gd tests/unit/test_reward_pick.gd
git commit -m "refactor: reuse reward panel for expedition choices"
```

---

### Task 4: Prepare Wasteland as the Compact Encounter Room

**Files:**
- Modify: `scripts/world/wasteland.gd`
- Modify: `tests/unit/test_wasteland.gd`

**Interfaces:**
- Produces: `Wasteland.prepare_room(objective_id: StringName) -> void`
- Produces: `Wasteland.get_repair_target() -> RepairPoint`
- Produces: `Wasteland.clear_room_enemies() -> void`
- Keeps: current bounded floor, walls, wrecks, and `RepairPoint`

- [ ] **Step 1: Add failing room-preparation tests**

Append to `tests/unit/test_wasteland.gd`:

```gdscript
func test_prepare_room_toggles_repair_target() -> void:
	var room := preload("res://scenes/run/wasteland.tscn").instantiate() as Wasteland
	add_child_autofree(room)
	await get_tree().process_frame
	room.prepare_room(&"purge")
	assert_false(room.get_repair_target().visible)
	room.prepare_room(&"repair")
	assert_true(room.get_repair_target().visible)


func test_room_is_registered_for_expedition_lookup() -> void:
	var room := preload("res://scenes/run/wasteland.tscn").instantiate() as Wasteland
	add_child_autofree(room)
	await get_tree().process_frame
	assert_true(room.is_in_group("expedition_room"))
```

- [ ] **Step 2: Run and verify failure**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_wasteland -gexit
```

- [ ] **Step 3: Add the room API by reusing existing children**

Update `_ready()`:

```gdscript
func _ready() -> void:
	add_to_group("expedition_room")
	if get_node_or_null("Floor") == null:
		_build_map()
```

Add:

```gdscript
func prepare_room(objective_id: StringName) -> void:
	clear_room_enemies()
	var target := get_repair_target()
	if target:
		target.visible = objective_id == &"repair"
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	if machine:
		machine.global_position = global_position


func get_repair_target() -> RepairPoint:
	return get_node_or_null("RepairPoint") as RepairPoint


func clear_room_enemies() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(enemy):
			enemy.queue_free()
```

- [ ] **Step 4: Run tests**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_wasteland -gexit
```

Expected: all Wasteland tests pass.

- [ ] **Step 5: Commit**

```bash
git add scripts/world/wasteland.gd tests/unit/test_wasteland.gd
git commit -m "feat: prepare wasteland as compact expedition room"
```

---

### Task 5: Add Explicit Expedition Mode to the Existing Wave System

**Files:**
- Modify: `scripts/systems/wave_logic.gd`
- Modify: `scripts/systems/wave_system.gd`
- Modify: `tests/unit/test_wave_logic.gd`

**Interfaces:**
- Produces: `WaveLogic.pulse_plan_for(profile_id: String, objective_id: StringName) -> Array`
- Produces: `WaveSystem.start_expedition_encounter(encounter: Dictionary) -> bool`
- Produces: `WaveSystem.stop_expedition_encounter(clear_enemies: bool = true) -> void`
- Produces: `WaveSystem.expedition_wave_cleared`
- Keeps: current beacon-driven behavior whenever `expedition_active == false`

- [ ] **Step 1: Add failing survival-plan tests**

Append to `tests/unit/test_wave_logic.gd`:

```gdscript
func test_survive_plan_spans_the_objective_timer() -> void:
	var plan := WaveLogic.pulse_plan_for("b", &"survive")
	assert_eq(plan.size(), 5)
	assert_eq(float(plan[0]["t"]), 0.0)
	assert_gte(float(plan[-1]["t"]), 28.0)


func test_non_survive_plan_reuses_existing_profile() -> void:
	assert_eq(WaveLogic.pulse_plan_for("c", &"purge"), WaveLogic.pulse_plan("c"))
	assert_eq(WaveLogic.pulse_plan_for("c", &"repair"), WaveLogic.pulse_plan("c"))
```

- [ ] **Step 2: Run and verify failure**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_wave_logic -gexit
```

- [ ] **Step 3: Add the survival schedule**

Append to `scripts/systems/wave_logic.gd`:

```gdscript
static func pulse_plan_for(profile_id: String, objective_id: StringName) -> Array:
	if objective_id != &"survive":
		return pulse_plan(profile_id)
	return [
		{"t": 0.0, "frac": 0.45},
		{"t": 7.0, "frac": 0.45},
		{"t": 14.0, "frac": 0.5},
		{"t": 21.0, "frac": 0.55},
		{"t": 28.0, "frac": 0.6},
	]
```

- [ ] **Step 4: Add a callable branch to WaveSystem**

Add state and signal near the top:

```gdscript
signal expedition_wave_cleared

var expedition_active: bool = false
var _expedition_objective: StringName = &""
```

Add:

```gdscript
func start_expedition_encounter(encounter: Dictionary) -> bool:
	if expedition_active:
		return false
	expedition_active = true
	_expedition_objective = StringName(encounter.get("objective_id", &"purge"))
	logic.state = WaveLogic.State.COMBAT
	_prev_state = WaveLogic.State.COMBAT
	_begin_combat_spawns()
	logic.notify_combat_spawned()
	return true


func stop_expedition_encounter(clear_enemies: bool = true) -> void:
	expedition_active = false
	_expedition_objective = &""
	logic.reset_for_next_beacon()
	_prev_state = WaveLogic.State.IDLE
	_clear_spawn_state()
	if clear_enemies:
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(enemy):
				enemy.queue_free()


func _process_expedition(delta: float) -> void:
	_tick_pulses_and_queue(delta)
	_update_banner()
	if _wave_fully_cleared():
		expedition_active = false
		logic.state = WaveLogic.State.DONE
		_clear_spawn_state()
		expedition_wave_cleared.emit()
```

At the start of `_process(delta)` after the `run_over` guard:

```gdscript
	if expedition_active:
		_process_expedition(delta)
		return
```

Make `_active_zone_id()` prefer the selected route:

```gdscript
func _active_zone_id() -> String:
	if expedition_active and not RunState.current_encounter.is_empty():
		return str(RunState.current_encounter.get("profile_id", "b"))
	var bs := _beacon_system()
	if bs == null:
		return "b"
	var id := bs.get_logic().active_id
	return id if id != "" else "b"
```

Change the pulse assignment inside `_begin_combat_spawns()`:

```gdscript
	_pulses = WaveLogic.pulse_plan_for(_active_zone_id(), _expedition_objective).duplicate(true)
```

Do not duplicate any enemy spawning code. `_enqueue_pulse`, `_job`, `_spawn_one`, current enemy scenes, elite rules, and boss rules remain the single implementation.

- [ ] **Step 5: Run wave and enemy-plan tests**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_wave_logic -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_wave_elite_plan -gexit
```

Expected: all pass.

- [ ] **Step 6: Commit**

```bash
git add scripts/systems/wave_logic.gd scripts/systems/wave_system.gd tests/unit/test_wave_logic.gd
git commit -m "feat: run existing waves as explicit encounters"
```

---

### Task 6: Orchestrate Route, Objective, Reward, Checkpoint, and Outcomes

**Files:**
- Create: `scripts/systems/expedition_system.gd`
- Create: `tests/unit/test_expedition_flow.gd`
- Modify: `scripts/systems/repair_system.gd`
- Modify: `scripts/systems/reward_system.gd`
- Modify: `scripts/systems/wave_system.gd`
- Modify: `scripts/machine/machine.gd`
- Modify: `autoload/run_state.gd`
- Modify: `scenes/run/run.tscn`
- Modify: `ui/result_modal.gd`
- Modify: `tests/unit/test_damage_and_result.gd`
- Modify: `tests/unit/test_wasteland.gd`
- Modify: `tests/unit/test_world_map.gd`

**Interfaces:**
- Consumes: all interfaces from Tasks 1–5
- Produces: `ExpeditionSystem.objective_text() -> String`
- Produces: `ExpeditionSystem.status_line() -> String`
- Produces: a complete main-scene path from Workshop to retreat/victory/defeat

- [ ] **Step 1: Write the main-scene and state-transition smoke tests**

```gdscript
# tests/unit/test_expedition_flow.gd
extends GutTest


func before_each() -> void:
	RunState.reset()
	RunState.begin_expedition(42)
	get_tree().paused = false


func after_each() -> void:
	get_tree().paused = false
	RunState.reset()


func test_main_run_uses_room_and_expedition_system() -> void:
	var run := preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(run.has_node("Wasteland"))
	assert_true(run.has_node("Systems/ExpeditionSystem"))
	assert_false(run.has_node("WorldMap"))
	assert_false(run.has_node("Systems/BeaconSystem"))


func test_route_choice_enters_prepare() -> void:
	var run := preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	await get_tree().process_frame
	await get_tree().process_frame
	var expedition := run.get_node("Systems/ExpeditionSystem")
	expedition._on_panel_choice(&"route_0")
	assert_eq(RunState.expedition_phase, RunState.ExpeditionPhase.PREPARE)
	assert_false(RunState.current_encounter.is_empty())
	assert_false(get_tree().paused)


```

Append to `tests/unit/test_repair_system.gd`:

```gdscript
func after_each() -> void:
	RunState.reset()


func test_compact_repair_target_progresses_in_repair_combat() -> void:
	RunState.reset()
	RunState.begin_expedition(1)
	RunState.current_encounter = {"objective_id": &"repair"}
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	var room := preload("res://scenes/run/wasteland.tscn").instantiate() as Wasteland
	var machine := preload("res://scenes/run/machine.tscn").instantiate() as Machine
	var repair := RepairSystem.new()
	add_child_autofree(room)
	add_child_autofree(machine)
	add_child_autofree(repair)
	await get_tree().process_frame
	room.prepare_room(&"repair")
	assert_true(machine.place_module(Vector2i(0, 1), &"purifier", true))
	var before := RunState.repair
	repair._process(1.0)
	assert_gt(RunState.repair, before)
```

- [ ] **Step 2: Run and verify failure**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_expedition_flow -gexit
```

- [ ] **Step 3: Create the orchestration script**

```gdscript
# scripts/systems/expedition_system.gd
class_name ExpeditionSystem
extends Node

var _route_options: Array[Dictionary] = []
var _pending_reward: Dictionary = {}
var _enemies_cleared: bool = false
var _waiting_protocol: bool = false
var _completing: bool = false
var _survive_left: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("expedition_system")
	call_deferred("_wire_and_start")


func _wire_and_start() -> void:
	var panel := _panel()
	var wave := _wave()
	var reward := _reward_system()
	if panel and not panel.choice_made.is_connected(_on_panel_choice):
		panel.choice_made.connect(_on_panel_choice)
	if wave and not wave.expedition_wave_cleared.is_connected(_on_wave_cleared):
		wave.expedition_wave_cleared.connect(_on_wave_cleared)
	if reward and not reward.offer_finished.is_connected(_on_protocol_finished):
		reward.offer_finished.connect(_on_protocol_finished)
	if RunState.run_seed < 0:
		RunState.begin_expedition(randi())
	_show_routes()


func _unhandled_input(event: InputEvent) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	if RunState.expedition_phase == RunState.ExpeditionPhase.PREPARE and event.is_action_pressed("ui_accept"):
		_start_current_encounter()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if RunState.run_over or RunState.expedition_phase != RunState.ExpeditionPhase.COMBAT:
		return
	var objective: StringName = RunState.current_encounter.get("objective_id", &"purge")
	if objective == &"survive":
		_survive_left = maxf(0.0, _survive_left - delta)
		if _survive_left <= 0.0:
			_wave().stop_expedition_encounter(true)
			_complete_encounter()
	elif objective == &"repair" and _enemies_cleared and RunState.repair >= 100.0:
		_complete_encounter()


func _show_routes() -> void:
	_completing = false
	RunState.current_encounter.clear()
	RunState.set_expedition_phase(RunState.ExpeditionPhase.ROUTE)
	_route_options = ExpeditionLogic.route_options(
		RunState.segment_index,
		RunState.room_index,
		RunState.run_seed
	)
	var actions: Array[Dictionary] = []
	for encounter in _route_options:
		var card := ExpeditionLogic.public_card(encounter)
		actions.append({"id": card["id"], "label": card["text"]})
	_show_actions(
		"选择远征路线",
		"区段 %d · 房间 %d/%d；具体掉落通关后揭晓" % [
			RunState.segment_index + 1,
			RunState.room_index + 1,
			ExpeditionLogic.rooms_in_segment(RunState.segment_index),
		],
		actions
	)


func _on_panel_choice(id: StringName) -> void:
	if _waiting_protocol:
		return
	match RunState.expedition_phase:
		RunState.ExpeditionPhase.ROUTE:
			var text := str(id)
			if text.begins_with("route_"):
				_prepare_route(text.substr(6).to_int())
		RunState.ExpeditionPhase.REWARD:
			if id == &"claim_reward":
				_claim_reward()
		RunState.ExpeditionPhase.CHECKPOINT:
			if id == &"continue":
				RunState.segment_index += 1
				RunState.room_index = 0
				_hide_actions()
				_show_routes()
			elif id == &"retreat":
				_hide_actions()
				RunState.finish_expedition(RunState.Outcome.RETREATED)
			elif id == &"finish":
				_hide_actions()
				RunState.finish_expedition(RunState.Outcome.VICTORY)


func _prepare_route(route_index: int) -> void:
	if route_index < 0 or route_index >= _route_options.size():
		return
	RunState.current_encounter = _route_options[route_index].duplicate(true)
	RunState.repair = 0.0
	RunState.repair_changed.emit(RunState.repair)
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	var room := _room()
	if room:
		room.prepare_room(StringName(RunState.current_encounter["objective_id"]))
	_hide_actions()
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_toast"):
		hud.show_toast("整备完成后按 Enter 开始任务", Color(0.65, 0.9, 1.0), 2.0)


func _start_current_encounter() -> void:
	if RunState.current_encounter.is_empty():
		return
	_enemies_cleared = false
	_completing = false
	_survive_left = float(RunState.current_encounter.get("survive_seconds", 30.0))
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	_wave().start_expedition_encounter(RunState.current_encounter)


func _on_wave_cleared() -> void:
	_enemies_cleared = true
	var objective: StringName = RunState.current_encounter.get("objective_id", &"purge")
	if objective == &"purge":
		_complete_encounter()
	elif objective == &"repair" and RunState.repair >= 100.0:
		_complete_encounter()


func _complete_encounter() -> void:
	if _completing or RunState.run_over:
		return
	_completing = true
	RunState.set_expedition_phase(RunState.ExpeditionPhase.REWARD)
	_pending_reward = ExpeditionLogic.reward_for(RunState.current_encounter)
	if StringName(_pending_reward["kind"]) == &"protocol":
		_waiting_protocol = true
		_reward_system().offer_protocol()
	else:
		_show_actions("战利品揭晓", str(_pending_reward["label"]), [
			{"id": &"claim_reward", "label": "收下并继续"},
		])


func _claim_reward() -> void:
	match StringName(_pending_reward.get("kind", &"")):
		&"metal":
			RunState.add_metal(int(_pending_reward["amount"]))
		&"scrap_core":
			RunState.add_uninsured_scrap(int(_pending_reward["amount"]))
	_pending_reward.clear()
	_hide_actions()
	_advance_after_reward()


func _on_protocol_finished() -> void:
	if not _waiting_protocol:
		return
	_waiting_protocol = false
	_pending_reward.clear()
	_advance_after_reward()


func _advance_after_reward() -> void:
	if ExpeditionLogic.is_segment_end(RunState.segment_index, RunState.room_index):
		_reach_checkpoint()
	else:
		RunState.room_index += 1
		_show_routes()


func _reach_checkpoint() -> void:
	var secured := RunState.insure_current_segment()
	MetaProgress.settle_checkpoint(secured)
	RunState.home_days_advanced += 1
	RunState.set_expedition_phase(RunState.ExpeditionPhase.CHECKPOINT)
	var hint := "本段保险 💠%d · 家园进入第 %d 天 · 累计保险 💠%d" % [
		secured,
		MetaProgress.home_day,
		RunState.insured_scrap_core,
	]
	if ExpeditionLogic.is_final_room(RunState.segment_index, RunState.room_index):
		_show_actions("远征完成", hint, [{"id": &"finish", "label": "返回家园"}])
	else:
		_show_actions("撤离点", hint, [
			{"id": &"retreat", "label": "带保险战利品回家"},
			{"id": &"continue", "label": "保留损伤，继续深入"},
		])


func objective_text() -> String:
	match RunState.expedition_phase:
		RunState.ExpeditionPhase.ROUTE:
			return "🎯 选择任务、威胁与奖励类别"
		RunState.ExpeditionPhase.PREPARE:
			return "🎯 安全整备：B 建造/修理，Enter 开始"
		RunState.ExpeditionPhase.COMBAT:
			var objective: StringName = RunState.current_encounter.get("objective_id", &"purge")
			if objective == &"repair":
				return "🎯 修复目标至 100%% 并清除标记敌人：%.0f%%" % RunState.repair
			if objective == &"survive":
				return "🎯 核心存活：还剩 %.0f 秒" % ceilf(_survive_left)
			return "🎯 消灭全部标记敌人"
		RunState.ExpeditionPhase.REWARD:
			return "🎯 领取战利品"
		RunState.ExpeditionPhase.CHECKPOINT:
			return "🎯 选择返回或继续深入"
		_:
			return ""


func status_line() -> String:
	return "🧭 区段 %d/3 · 房间 %d/%d · 已保险 💠%d" % [
		RunState.segment_index + 1,
		RunState.room_index + 1,
		ExpeditionLogic.rooms_in_segment(RunState.segment_index),
		RunState.insured_scrap_core,
	]


func _show_actions(title: String, hint: String, actions: Array[Dictionary]) -> void:
	get_tree().paused = true
	_panel().show_actions(title, hint, actions)


func _hide_actions() -> void:
	var panel := _panel()
	if panel:
		panel.hide_panel()
	get_tree().paused = false


func _panel() -> Node:
	return get_tree().get_first_node_in_group("reward_panel")


func _wave() -> WaveSystem:
	return get_tree().get_first_node_in_group("wave_system") as WaveSystem


func _reward_system() -> RewardSystem:
	return get_tree().get_first_node_in_group("reward_system") as RewardSystem


func _room() -> Wasteland:
	return get_tree().get_first_node_in_group("expedition_room") as Wasteland
```

- [ ] **Step 4: Point RepairSystem at the compact room target**

Keep `weight_for_def`, `purifier_weight`, and `compute_repair` unchanged. Replace only `_process`:

```gdscript
func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	if RunState.expedition_phase != RunState.ExpeditionPhase.COMBAT:
		return
	if StringName(RunState.current_encounter.get("objective_id", &"")) != &"repair":
		return
	var machine := get_tree().get_first_node_in_group("machine") as Machine
	var target := get_tree().get_first_node_in_group("repair_point") as RepairPoint
	if machine == null or target == null or not target.visible:
		return
	if machine.global_position.distance_to(target.global_position) > Balance.REPAIR_RANGE:
		return
	var weight := purifier_weight(machine)
	if weight <= 0.0:
		return
	var energy_rt := get_tree().get_first_node_in_group("energy_runtime") as EnergyRuntime
	var throttle := energy_rt.get_throttle() if energy_rt else 1.0
	RunState.repair = compute_repair(RunState.repair, weight, delta, throttle)
	RunState.repair_changed.emit(RunState.repair)
```

- [ ] **Step 5: Switch only the main run scene**

In `scenes/run/run.tscn`:

- Replace the `world_map.tscn` external resource with `wasteland.tscn`.
- Add `scripts/systems/expedition_system.gd` as an external script.
- Rename the root child instance from `WorldMap` to `Wasteland`.
- Set `Machine.position = Vector2(0, 0)`.
- Remove main-run nodes `BeaconSystem`, `ZoneHazardSystem`, `AmbientSpawnSystem`, and `ExploreFog`.
- Add:

```text
[ext_resource type="Script" path="res://scripts/systems/expedition_system.gd" id="20_expedition"]

[node name="ExpeditionSystem" type="Node" parent="Systems"]
process_mode = 3
script = ExtResource("20_expedition")
```

Keep `EnergyRuntime`, `HarvestSystem`, `RepairSystem`, `BuildSystem`, `WaveSystem`, `TurretSystem`, `CommandSystem`, `RewardSystem`, and all existing combat UI.

In `tests/unit/test_world_map.gd`, delete only `test_run_includes_world_map_before_machine`; all standalone corridor-map tests remain.

Replace `test_run_includes_world_map_before_machine` in `tests/unit/test_wasteland.gd` with:

```gdscript
func test_main_run_includes_wasteland_before_machine() -> void:
	var run := preload("res://scenes/run/run.tscn").instantiate()
	add_child_autofree(run)
	await get_tree().process_frame
	assert_true(run.has_node("Wasteland"))
	assert_true(run.has_node("Machine"))
	assert_lt(run.get_node("Wasteland").get_index(), run.get_node("Machine").get_index())
```

- [ ] **Step 6: Remove the temporary beacon-compatibility branches**

Now that the main run no longer contains `BeaconSystem`, make `RewardSystem` callable-only:

```gdscript
func offer_protocol() -> bool:
	if _showing:
		return false
	_open_pick()
	return true


func _open_pick() -> void:
	_showing = true
	get_tree().paused = true
	var entries := RunBuffs.load_pool_entries()
	var ids := BuffOfferLogic.pick_three(entries)
	var defs: Array[BuffDef] = []
	for id in ids:
		var def := RunBuffs.get_def(id)
		if def:
			defs.append(def)
	var panel := _reward_panel()
	if panel:
		panel.show_buff_choices(defs)


func choose(id: StringName) -> void:
	if not _showing:
		return
	_showing = false
	var def := RunBuffs.get_def(id)
	if def:
		RunBuffs.apply_buff_def(def)
	var panel := _reward_panel()
	if panel:
		panel.hide_panel()
	get_tree().paused = false
	offer_finished.emit()
```

Delete `_manual_offer`, `_process()`, `_finish_reward()`, and `_beacon_system()` from `RewardSystem`. Replace the two-argument-compatible `_open_pick(manual)` from Task 3 with the zero-argument version above so no deleted `_manual_offer` reference remains.

Make `WaveSystem._process()` expedition-only:

```gdscript
func _process(delta: float) -> void:
	if RunState.run_over or not expedition_active:
		return
	_process_expedition(delta)
```

Reduce `_active_zone_id()` to:

```gdscript
func _active_zone_id() -> String:
	return str(RunState.current_encounter.get("profile_id", "b"))
```

Delete the runtime-only beacon functions and branches from `WaveSystem`: `debug_force_prepare()`, `reset_for_next_beacon()`, `_active_prepare_time()`, `_beacon_system()`, `_clear_ambient_enemies()`, and `_on_wave_cleared()`. Keep the shared spawn functions and `debug_mark_wave_cleared()`.

The historical `BeaconLogic`, `BeaconSystem`, `WorldMap`, and their standalone tests remain; they simply are not dependencies of the new wave runtime.

After result handling moves to `expedition_ended`, delete the compatibility `run_ended` signal and `end_run(won)` method from `RunState`, and remove `run_ended.emit(...)` from `finish_expedition()`.

Change the core-death call in `Machine.apply_damage_to_cell()`:

```gdscript
			RunState.finish_expedition(RunState.Outcome.DEFEAT)
```

- [ ] **Step 7: Render three explicit outcomes and remove end-of-run double payout**

Change `ui/result_modal.gd` to connect only `RunState.expedition_ended`:

```gdscript
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	panel.visible = false
	RunState.expedition_ended.connect(_on_expedition_ended)
	restart_button.pressed.connect(_on_restart)


func _on_expedition_ended(outcome: int) -> void:
	get_tree().paused = true
	visible = true
	panel.visible = true
	match outcome:
		RunState.Outcome.VICTORY:
			title_label.text = "🏁 远征完成"
		RunState.Outcome.RETREATED:
			title_label.text = "🏠 安全撤离"
		_:
			title_label.text = "💥 核心损毁"
	var mins := int(RunState.elapsed) / 60
	var secs := int(RunState.elapsed) % 60
	stats_label.text = "⏱ 用时 %02d:%02d\n🔧 建造模块 %d\n💠 已保险 %d\n💠 本段损失 %d\n🌍 核心耐久 %.0f" % [
		mins,
		secs,
		RunState.modules_built,
		RunState.insured_scrap_core,
		RunState.lost_scrap_core,
		RunState.core_hp,
	]
	restart_button.text = "返回家园"
```

Delete `MetaProgress.grant_run_scrap(...)` from the result path. Insurance already entered `MetaProgress` at each checkpoint.

Update result tests to watch `expedition_ended` and call:

```gdscript
RunState.finish_expedition(RunState.Outcome.DEFEAT)
RunState.finish_expedition(RunState.Outcome.RETREATED)
RunState.finish_expedition(RunState.Outcome.VICTORY)
```

and assert the three titles above.

- [ ] **Step 8: Run integration-focused tests**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_expedition_flow -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_repair_system -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_damage_and_result -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_wasteland -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_world_map -gexit
```

Expected: all pass.

- [ ] **Step 9: Commit**

```bash
git add autoload/run_state.gd scripts/machine/machine.gd scripts/systems/expedition_system.gd scripts/systems/repair_system.gd scripts/systems/reward_system.gd scripts/systems/wave_system.gd scenes/run/run.tscn ui/result_modal.gd tests/unit/test_expedition_flow.gd tests/unit/test_damage_and_result.gd tests/unit/test_wasteland.gd tests/unit/test_world_map.gd
git commit -m "feat: replace main map loop with room expeditions"
```

---

### Task 7: Safe-Phase Building and Run-Metal Module Repair

**Files:**
- Modify: `scripts/systems/build_system.gd`
- Modify: `scripts/machine/machine.gd`
- Modify: `ui/build_panel.tscn`
- Modify: `tests/unit/test_build_system.gd`
- Modify: `tests/unit/test_machine.gd`

**Interfaces:**
- Produces: `BuildSystem.force_close() -> void`
- Produces: `Machine.repair_module(cell: Vector2i) -> bool`
- Enforces: paid placement, dismantling, and repair return `false` outside `PREPARE`

- [ ] **Step 1: Add failing machine mutation and repair tests**

Append to `tests/unit/test_machine.gd`:

```gdscript
func test_paid_mutations_blocked_during_combat() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	assert_false(machine.place_module(Vector2i(0, 1), &"solar", false))
	assert_false(machine.dismantle(Vector2i(1, 0)))


func test_safe_prepare_repairs_damaged_module_with_metal() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(machine.place_module(Vector2i(0, 1), &"solar", true))
	var view: ModuleView = machine.modules[Vector2i(0, 1)]
	view.hp = view.def.max_hp * 0.5
	var before := RunState.metal
	assert_true(machine.repair_module(Vector2i(0, 1)))
	assert_eq(view.hp, view.def.max_hp)
	assert_lt(RunState.metal, before)


func test_repair_rejects_full_health_and_combat() -> void:
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(machine.place_module(Vector2i(0, 1), &"solar", true))
	assert_false(machine.repair_module(Vector2i(0, 1)))
	machine.modules[Vector2i(0, 1)].hp *= 0.5
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	assert_false(machine.repair_module(Vector2i(0, 1)))
```

In `before_each()`, add:

```gdscript
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
```

Append to `tests/unit/test_build_system.gd`:

```gdscript
func test_run_state_build_permission_matches_prepare_only() -> void:
	RunState.reset()
	RunState.set_expedition_phase(RunState.ExpeditionPhase.PREPARE)
	assert_true(RunState.can_build())
	RunState.set_expedition_phase(RunState.ExpeditionPhase.COMBAT)
	assert_false(RunState.can_build())
```

- [ ] **Step 2: Run and verify failure**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_machine -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_build_system -gexit
```

- [ ] **Step 3: Enforce the permission at the shared Machine boundary**

At the top of `place_module()` after the definition check:

```gdscript
	if not free and not RunState.can_build():
		return false
```

At the top of `dismantle()`:

```gdscript
	if not RunState.can_build():
		return false
```

Add:

```gdscript
func repair_module(cell: Vector2i) -> bool:
	if not RunState.can_build() or not modules.has(cell):
		return false
	var view: ModuleView = modules[cell]
	var max_hp := RunState.core_hp_max if view.def.is_core else view.def.max_hp
	var current_hp := RunState.core_hp if view.def.is_core else view.hp
	var missing := maxf(0.0, max_hp - current_hp)
	if missing <= 0.01 or max_hp <= 0.0:
		return false
	var metal_value := 40 if view.def.is_core else maxi(1, view.def.metal_cost)
	var cost := maxi(1, ceili((missing / max_hp) * float(metal_value) * 0.5))
	if not RunState.spend_metal(cost):
		return false
	if view.def.is_core:
		RunState.core_hp = RunState.core_hp_max
		RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)
		view.hp = RunState.core_hp
	else:
		view.hp = view.def.max_hp
	view.refresh_damage_visual()
	return true
```

- [ ] **Step 4: Gate BuildSystem and repair on left-clicking an occupied cell**

At the start of the toggle branch:

```gdscript
	if event.is_action_pressed("toggle_build"):
		if RunState.can_build():
			_set_build_mode(not RunState.build_mode)
		get_viewport().set_input_as_handled()
		return
```

Replace the left-click action:

```gdscript
		if event.button_index == MOUSE_BUTTON_LEFT:
			if machine.modules.has(cell):
				machine.repair_module(cell)
			else:
				machine.place_module(cell, panel.selected_id)
			get_viewport().set_input_as_handled()
```

Add:

```gdscript
func force_close() -> void:
	if RunState.build_mode:
		_set_build_mode(false)
```

Guard `_set_build_mode`:

```gdscript
func _set_build_mode(active: bool) -> void:
	if active and (is_free_placing() or not RunState.can_build()):
		return
	RunState.set_build_mode(active)
	get_tree().paused = active
	var panel := _get_panel()
	if panel:
		panel.visible = active
	if not active:
		_hide_ghost()
```

Before `ExpeditionSystem` starts combat, call:

```gdscript
	var build := get_tree().get_first_node_in_group("build_system") as BuildSystem
	if build:
		build.force_close()
```

Change the hint in `ui/build_panel.tscn`:

```text
text = "左键放置/修理 · 右键拆除 · 仅安全整备可用"
```

- [ ] **Step 5: Run machine, build, damage, and expedition tests**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_machine -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_build_system -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_damage_and_result -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_expedition -gexit
```

Expected: all pass.

- [ ] **Step 6: Commit**

```bash
git add scripts/systems/build_system.gd scripts/machine/machine.gd scripts/systems/expedition_system.gd ui/build_panel.tscn tests/unit/test_build_system.gd tests/unit/test_machine.gd
git commit -m "feat: restrict construction and repair to safe prep"
```

---

### Task 8: Expedition HUD, Workshop Copy, Documentation, and Acceptance Gate

**Files:**
- Modify: `ui/hud.gd`
- Modify: `ui/hud.tscn`
- Modify: `ui/workshop.gd`
- Modify: `README.md`

**Interfaces:**
- Consumes: `ExpeditionSystem.objective_text()` and `status_line()`
- Produces: player-visible proof of route position, objective progress, insurance, day, and controls

- [ ] **Step 1: Route HUD text through ExpeditionSystem**

Add:

```gdscript
func _expedition_system() -> ExpeditionSystem:
	return get_tree().get_first_node_in_group("expedition_system") as ExpeditionSystem
```

At the start of `_current_objective()` after the `run_over` guard:

```gdscript
	var expedition := _expedition_system()
	if expedition:
		return expedition.objective_text()
```

In `_update_stats()`, keep metal, energy, and core in the initial `lines` array, then append either expedition status or the two legacy repair/beacon lines:

```gdscript
	var expedition := _expedition_system()
	if expedition:
		lines.append(expedition.status_line())
	else:
		lines.append("🌱 修复 %s %.0f%%  →%.0f%%波次" % [
			_bar(repair_r), RunState.repair, Balance.WAVE_REPAIR_THRESHOLD
		])
		lines.append(_beacon_progress_line())
```

Keep the legacy beacon helpers for the standalone historical prototype; the main run no longer calls them.

At the start of `_update_status_strip()` after `_ensure_status()` and its `_status_label == null` guard, return an expedition-specific development strip before the old zone/surface code:

```gdscript
	var expedition := _expedition_system()
	if expedition:
		var machine := _machine()
		var exp_parts: PackedStringArray = [
			expedition.status_line(),
			_wave_dev_status(),
			_protocol_status(),
		]
		if machine:
			exp_parts.append("坐标 %.0f,%.0f" % [machine.global_position.x, machine.global_position.y])
		_status_label.text = "  |  ".join(exp_parts)
		_status_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.95, 1.0))
		return
```

Set `MinimapFrame.visible = false` in `ui/hud.tscn`. Do not delete the minimap code or its map tests.

- [ ] **Step 2: Show the event-driven home day in the existing workshop**

Change the title:

```gdscript
	title.text = "家园工坊"
```

Change `_sc_label` text in `_refresh()`:

```gdscript
	_sc_label.text = "第 %d 天 · 💠 废料核心：%d" % [MetaProgress.home_day, MetaProgress.scrap_core]
```

In `_on_start()`, after reset:

```gdscript
	RunState.begin_expedition(randi())
```

Keep existing upgrade and unlock controls in this slice; they serve as the temporary safe-hub UI until the home-management slice replaces their layout.

- [ ] **Step 3: Rewrite README's main loop and controls**

The top-level flow must read:

```text
家园工坊 → 路线三信息选择 → 安全整备 → 紧凑任务房
→ 战利品揭晓 → 2/3/1 房间区段 → 撤离点保险并推进一天
→ 返回或继续深入 → 最终执行者
```

Document:

- `B`: only opens build/repair in safe preparation.
- `Enter`: starts the selected encounter.
- Left click in build mode: place on empty cell, fully repair a damaged occupied cell.
- Right click in build mode: dismantle non-core module.
- Route card fields: objective, major threat, reward category.
- Initial objective set: purge, repair, survive.
- Checkpoint defeat rule: only current incomplete segment cargo is lost.
- `WorldMap` corridor content is a retained historical prototype, not the main loop.

Remove statements that the active run is A→B→C→D free exploration or that end-of-run beacon payout is the current economy.

- [ ] **Step 4: Run the complete automated suite**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected:

- Exit code `0`.
- No parse errors.
- All pre-existing non-retired unit tests pass.
- New expedition logic, state, flow, repair, outcome, and build tests pass.

- [ ] **Step 5: Run a manual acceptance pass**

```bash
godot --path . --editor
```

Verify in this exact order:

1. F6/F5 enters 家园工坊 and displays the saved day and Scrap Core.
2. 开始远征 opens a route panel with only objective, threat, and reward category.
3. Selecting a route enters a quiet bounded room; `B` opens build/repair and `Enter` starts combat.
4. Pressing `B` during combat does nothing and does not pause enemies.
5. Purge completes only after marked enemies are gone.
6. Repair completes only when the repair point is at 100% and marked enemies are gone.
7. Survive completes at 0 seconds with the core alive and clears remaining encounter enemies.
8. Exact metal, protocol, or Scrap Core appears only after victory.
9. The first checkpoint adds insured Scrap Core and exactly one home day before showing retreat/continue.
10. Retreat shows `安全撤离`; defeat in the next segment preserves prior insurance and reports only the current segment loss.
11. Continuing through the final single room spawns the Executor and ends with `远征完成`.
12. Returning to 家园工坊 shows the already-settled Scrap Core and day without a second payout.

- [ ] **Step 6: Commit**

```bash
git add ui/hud.gd ui/hud.tscn ui/workshop.gd README.md
git commit -m "docs: present the room expedition loop"
```

---

## Self-Review Gate Before Calling the Slice Complete

- Every route uses the same encounter dictionary for its public threat label and `WaveSystem` profile.
- `ExpeditionLogic.public_card()` cannot expose exact amounts or protocol IDs.
- Only `MetaProgress.settle_checkpoint()` credits insured Scrap Core and advances `home_day`.
- `ui/result_modal.gd` displays already-settled values and never calls `grant_run_scrap`.
- `RunState.finish_expedition(DEFEAT)` discards only `uninsured_scrap_core`.
- `Machine` is the shared enforcement boundary for paid placement, dismantle, and repair; UI checks are not the only guard.
- `WaveSystem` keeps one enemy-spawn implementation; expedition mode does not duplicate `_enqueue_pulse`, `_job`, or `_spawn_one`.
- `WorldMap` files and standalone map tests remain, while `scenes/run/run.tscn` has no active `WorldMap` or `BeaconSystem`.
- The full automated suite passes before the manual acceptance pass.
