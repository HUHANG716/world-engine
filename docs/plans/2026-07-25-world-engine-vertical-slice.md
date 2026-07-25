# World Engine Vertical Slice Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Ship a Godot 4 playable vertical slice: pilot a modular machine in one wasteland, build modules, push repair, survive one defense wave, win or lose.

**Architecture:** Single continuous `Run` scene. Machine is a grid of module nodes under one root. Systems (energy, build, repair, wave) are sibling nodes reading/writing `RunState`. Build mode pauses the tree; UI stays processable. Module definitions are Resources.

**Tech Stack:** Godot 4.x, GDScript, GUT (unit tests for pure logic), color-block placeholders

**Design doc:** `docs/plans/2026-07-25-world-engine-design.md`

---

## Prerequisites

- Godot 4.3+ installed and on PATH as `godot` (or set alias)
- Verify: `godot --version` prints 4.x

---

### Task 1: Godot project scaffold

**Files:**
- Create: `project.godot`
- Create: `icon.svg` (default ok)
- Create: `autoload/run_state.gd`
- Create: `scenes/main.tscn`
- Create: `scenes/run/run.tscn`
- Create: `scripts/run/run_root.gd`
- Create: `.gitignore`

**Step 1: Create `.gitignore`**

```
.godot/
*.translation
export.cfg
export_presets.cfg
.import/
*.apk
*.aab
*.zip
.DS_Store
```

**Step 2: Create `project.godot`**

```ini
; Engine configuration file.
config_version=5

[application]
config/name="World Engine"
run/main_scene="res://scenes/main.tscn"
config/features=PackedStringArray("4.3", "Forward Plus")

[autoload]
RunState="*res://autoload/run_state.gd"

[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"

[input]
move_left={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":-1,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":65,"key_label":0,"unicode":97,"location":0,"echo":false,"script":null)
]
}
move_right={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":-1,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":68,"key_label":0,"unicode":100,"location":0,"echo":false,"script":null)
]
}
move_up={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":-1,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":87,"key_label":0,"unicode":119,"location":0,"echo":false,"script":null)
]
}
move_down={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":-1,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":83,"key_label":0,"unicode":115,"location":0,"echo":false,"script":null)
]
}
toggle_build={
"deadzone": 0.5,
"events": [Object(InputEventKey,"resource_local_to_scene":false,"resource_name":"","device":-1,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"pressed":false,"keycode":0,"physical_keycode":66,"key_label":0,"unicode":98,"location":0,"echo":false,"script":null)
]
}

[layer_names]
2d_physics/layer_1="world"
2d_physics/layer_2="machine"
2d_physics/layer_3="enemy"
2d_physics/layer_4="pickup"
```

Note: If hand-editing input map is painful, create project in Godot editor once and re-add only the autoload + main scene paths. Prefer editor for input map.

**Step 3: Create minimal `autoload/run_state.gd`**

```gdscript
extends Node

signal metal_changed(value: int)
signal energy_changed(current: float, cap: float)
signal core_hp_changed(current: float, max_hp: float)
signal repair_changed(value: float)
signal build_mode_changed(active: bool)
signal run_ended(won: bool)

var metal: int = 40
var energy: float = 50.0
var energy_cap: float = 50.0
var core_hp: float = 100.0
var core_hp_max: float = 100.0
var repair: float = 0.0
var build_mode: bool = false
var run_over: bool = false
var modules_built: int = 0
var metal_spent: int = 0
var elapsed: float = 0.0

func reset() -> void:
	metal = 40
	energy = 50.0
	energy_cap = 50.0
	core_hp = 100.0
	core_hp_max = 100.0
	repair = 0.0
	build_mode = false
	run_over = false
	modules_built = 0
	metal_spent = 0
	elapsed = 0.0
	metal_changed.emit(metal)
	energy_changed.emit(energy, energy_cap)
	core_hp_changed.emit(core_hp, core_hp_max)
	repair_changed.emit(repair)

func add_metal(amount: int) -> void:
	metal += amount
	metal_changed.emit(metal)

func spend_metal(amount: int) -> bool:
	if metal < amount:
		return false
	metal -= amount
	metal_spent += amount
	metal_changed.emit(metal)
	return true

func set_build_mode(active: bool) -> void:
	build_mode = active
	build_mode_changed.emit(active)

func end_run(won: bool) -> void:
	if run_over:
		return
	run_over = true
	run_ended.emit(won)
```

**Step 4: Create `scenes/main.tscn` + script that loads Run**

`scripts/main.gd`:
```gdscript
extends Node

func _ready() -> void:
	RunState.reset()
	get_tree().change_scene_to_file("res://scenes/run/run.tscn")
```

`scenes/main.tscn`: Node + script `res://scripts/main.gd`

**Step 5: Create empty `scenes/run/run.tscn`**

Root `Node2D` name `Run`, script `scripts/run/run_root.gd`:

```gdscript
extends Node2D

func _process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		return
	RunState.elapsed += delta
```

**Step 6: Open in Godot once to generate `.godot` and confirm project loads**

Run: `godot --path . --quit-after 1`  
Expected: exits 0, no script errors

**Step 7: Commit**

```bash
git add .gitignore project.godot autoload scenes scripts icon.svg
git commit -m "chore: scaffold Godot 4 World Engine project"
```

---

### Task 2: Balance + ModuleDef resources

**Files:**
- Create: `data/balance.gd`
- Create: `data/modules/module_def.gd`
- Create: `data/modules/*.tres` (one per module)
- Create: `tests/test_module_def.gd` (after GUT install in Task 3 — skip test file until then if needed)

**Step 1: `data/balance.gd`**

```gdscript
class_name Balance
extends Object

const CELL_SIZE := 32.0
const BASE_MOVE_SPEED := 120.0
const SPEED_PER_LEG := 15.0
const START_METAL := 40
const START_ENERGY := 50.0
const START_ENERGY_CAP := 50.0
const CORE_HP := 100.0
const HARVEST_RANGE := 48.0
const HARVEST_RATE := 8.0  # metal per second base
const SCRAP_ARM_MULTIPLIER := 2.5
const REPAIR_RANGE := 64.0
const REPAIR_RATE := 4.0  # % per second per active purifier
const WAVE_REPAIR_THRESHOLD := 70.0
const PREPARE_TIME := 8.0
const DISMANTLE_REFUND := 0.5
const ENERGY_TICK := 0.25

# Wave
const SWEEPER_COUNT := 8
const CUTTER_COUNT := 1
const SWEEPER_HP := 30.0
const SWEEPER_SPEED := 70.0
const SWEEPER_DAMAGE := 8.0
const SWEEPER_ATTACK_INTERVAL := 1.0
const CUTTER_HP := 60.0
const CUTTER_SPEED := 55.0
const CUTTER_DAMAGE := 14.0
const CUTTER_ATTACK_INTERVAL := 1.2
```

**Step 2: `data/modules/module_def.gd`**

```gdscript
class_name ModuleDef
extends Resource

@export var id: StringName
@export var display_name: String
@export var metal_cost: int = 10
@export var max_hp: float = 50.0
@export var energy_produce: float = 0.0  # per second
@export var energy_consume: float = 0.0  # per second idle
@export var energy_cap_bonus: float = 0.0
@export var is_core: bool = false
@export var is_leg: bool = false
@export var is_turret: bool = false
@export var is_purifier: bool = false
@export var is_scrap_arm: bool = false
@export var turret_damage: float = 0.0
@export var turret_range: float = 160.0
@export var turret_cooldown: float = 0.5
@export var turret_energy_per_shot: float = 2.0
@export var color: Color = Color.WHITE
```

**Step 3: Create `.tres` files for each module**

Use Godot editor or script. Required IDs and values:

| id | name | cost | hp | produce | consume | flags | color |
|----|------|------|-----|---------|---------|-------|-------|
| core | World Core | 0 | 100 | 5 | 0 | is_core | #F5D76E |
| solar | Solar Panel | 15 | 40 | 4 | 0 | | #F4D03F |
| generator | Generator | 25 | 50 | 10 | 0 | | #E67E22 |
| battery | Battery | 20 | 40 | 0 | 0 | cap+40 | #5DADE2 |
| scrap_arm | Scrap Arm | 20 | 45 | 0 | 1 | is_scrap_arm | #AAB7B8 |
| purifier | Purifier | 30 | 45 | 0 | 3 | is_purifier | #58D68D |
| gun_turret | Gun Turret | 25 | 40 | 0 | 0.5 | is_turret dmg10 cd0.4 | #E74C3C |
| leg | Leg | 15 | 35 | 0 | 0 | is_leg | #85929E |

Example `data/modules/core.tres` (text resource):

```
[gd_resource type="Resource" script_class="ModuleDef" load_steps=2 format=3]

[ext_resource type="Script" path="res://data/modules/module_def.gd" id="1"]

[resource]
script = ExtResource("1")
id = &"core"
display_name = "World Core"
metal_cost = 0
max_hp = 100.0
energy_produce = 5.0
is_core = true
color = Color(0.96, 0.84, 0.43, 1)
```

Repeat for all 8.

**Step 4: Commit**

```bash
git add data
git commit -m "feat: add balance constants and module definitions"
```

---

### Task 3: Install GUT + grid logic tests

**Files:**
- Create: `addons/gut/` (via install)
- Create: `scripts/machine/module_grid.gd`
- Create: `tests/unit/test_module_grid.gd`
- Modify: `project.godot` (enable plugin)

**Step 1: Install GUT**

Option A — Asset library in editor: search “GUT”, install.  
Option B — clone release into `addons/gut`.

Enable plugin in Project Settings → Plugins.

**Step 2: Write failing tests `tests/unit/test_module_grid.gd`**

```gdscript
extends GutTest

var grid: ModuleGrid

func before_each() -> void:
	grid = ModuleGrid.new()

func test_place_core_at_origin() -> void:
	assert_true(grid.can_place(Vector2i.ZERO, true))
	assert_true(grid.place(Vector2i.ZERO, "core"))
	assert_eq(grid.get_id(Vector2i.ZERO), &"core")

func test_second_module_requires_adjacency() -> void:
	grid.place(Vector2i.ZERO, "core")
	assert_false(grid.can_place(Vector2i(2, 0), false))
	assert_true(grid.can_place(Vector2i(1, 0), false))

func test_cannot_overlap() -> void:
	grid.place(Vector2i.ZERO, "core")
	assert_false(grid.can_place(Vector2i.ZERO, false))

func test_remove_returns_id() -> void:
	grid.place(Vector2i.ZERO, "core")
	grid.place(Vector2i(1, 0), "leg")
	var removed = grid.remove(Vector2i(1, 0))
	assert_eq(removed, &"leg")
	assert_false(grid.has_cell(Vector2i(1, 0)))

func test_cannot_remove_core() -> void:
	grid.place(Vector2i.ZERO, "core")
	assert_eq(grid.remove(Vector2i.ZERO), &"")

func test_leg_count() -> void:
	grid.place(Vector2i.ZERO, "core")
	grid.place(Vector2i(1, 0), "leg")
	grid.place(Vector2i(0, 1), "leg")
	assert_eq(grid.count_with_prefix("leg"), 2)
```

Note: adapt `count_with_prefix` to `count_id(&"leg")` in implementation.

**Step 3: Run tests — expect FAIL**

Run: `godot --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit`  
Expected: FAIL (ModuleGrid not found)

**Step 4: Implement `scripts/machine/module_grid.gd`**

```gdscript
class_name ModuleGrid
extends RefCounted

var _cells: Dictionary = {}  # Vector2i -> StringName

func has_cell(cell: Vector2i) -> bool:
	return _cells.has(cell)

func get_id(cell: Vector2i) -> StringName:
	return _cells.get(cell, &"")

func all_cells() -> Array:
	return _cells.keys()

func can_place(cell: Vector2i, is_first: bool) -> bool:
	if _cells.has(cell):
		return false
	if is_first or _cells.is_empty():
		return true
	var dirs := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	for d in dirs:
		if _cells.has(cell + d):
			return true
	return false

func place(cell: Vector2i, id: StringName) -> bool:
	var is_first := _cells.is_empty()
	if not can_place(cell, is_first):
		return false
	_cells[cell] = id
	return true

func remove(cell: Vector2i) -> StringName:
	if not _cells.has(cell):
		return &""
	var id: StringName = _cells[cell]
	if id == &"core":
		return &""
	_cells.erase(cell)
	return id

func count_id(id: StringName) -> int:
	var n := 0
	for v in _cells.values():
		if v == id:
			n += 1
	return n

func find_cells_with(id: StringName) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k in _cells.keys():
		if _cells[k] == id:
			out.append(k)
	return out
```

Fix tests to use `count_id(&"leg")`.

**Step 5: Run tests — expect PASS**

**Step 6: Commit**

```bash
git add addons/gut scripts/machine/module_grid.gd tests project.godot
git commit -m "feat: module grid with GUT coverage"
```

---

### Task 4: Energy system (pure logic + tests)

**Files:**
- Create: `scripts/systems/energy_system.gd`
- Create: `tests/unit/test_energy_system.gd`

**Step 1: Failing tests**

```gdscript
extends GutTest

func test_net_positive_fills_until_cap() -> void:
	var e := EnergySimulator.new()
	e.energy = 10.0
	e.cap = 50.0
	e.produce = 10.0
	e.consume = 2.0
	e.tick(1.0)
	assert_almost_eq(e.energy, 18.0, 0.01)

func test_does_not_exceed_cap() -> void:
	var e := EnergySimulator.new()
	e.energy = 48.0
	e.cap = 50.0
	e.produce = 10.0
	e.consume = 0.0
	e.tick(1.0)
	assert_almost_eq(e.energy, 50.0, 0.01)

func test_throttle_factor_when_empty() -> void:
	var e := EnergySimulator.new()
	e.energy = 0.0
	e.cap = 50.0
	e.produce = 0.0
	e.consume = 5.0
	e.tick(1.0)
	assert_almost_eq(e.throttle, 0.0, 0.01)
	assert_almost_eq(e.energy, 0.0, 0.01)

func test_spend_fails_if_insufficient() -> void:
	var e := EnergySimulator.new()
	e.energy = 1.0
	assert_false(e.try_spend(3.0))
	assert_true(e.try_spend(1.0))
```

**Step 2: Implement `EnergySimulator` in `scripts/systems/energy_system.gd`**

```gdscript
class_name EnergySimulator
extends RefCounted

var energy: float = 0.0
var cap: float = 50.0
var produce: float = 0.0
var consume: float = 0.0
var throttle: float = 1.0  # 0..1 for optional systems

func tick(delta: float) -> void:
	var net := produce - consume
	energy = clampf(energy + net * delta, 0.0, cap)
	if consume <= 0.0:
		throttle = 1.0
	elif energy <= 0.001 and net <= 0.0:
		throttle = 0.0
	else:
		throttle = 1.0

func try_spend(amount: float) -> bool:
	if energy < amount:
		return false
	energy -= amount
	return true
```

Also create a Node wrapper later in Run that sums module produce/consume from machine each frame and writes `RunState`.

**Step 3: Tests PASS → commit**

```bash
git add scripts/systems/energy_system.gd tests/unit/test_energy_system.gd
git commit -m "feat: energy simulator with tests"
```

---

### Task 5: Machine scene — visuals, movement, starting modules

**Files:**
- Create: `scripts/machine/machine.gd`
- Create: `scripts/machine/module_view.gd`
- Create: `scenes/run/machine.tscn`
- Modify: `scenes/run/run.tscn` (instance machine)

**Step 1: `module_view.gd`** — ColorRect/Polygon representing one cell

```gdscript
class_name ModuleView
extends Node2D

var cell: Vector2i
var def: ModuleDef
var hp: float

@onready var _body: Polygon2D = $Body
@onready var _label: Label = $Label

func setup(p_cell: Vector2i, p_def: ModuleDef) -> void:
	cell = p_cell
	def = p_def
	hp = p_def.max_hp
	position = Vector2(cell) * Balance.CELL_SIZE
	_body.color = p_def.color
	_label.text = str(p_def.id).substr(0, 3)
	# Body polygon: unit square centered or corner-aligned — pick corner-aligned
```

Polygon points for 32×32 square; outline darker modulate when damaged.

**Step 2: `machine.gd`**

```gdscript
class_name Machine
extends CharacterBody2D

signal module_added(cell: Vector2i, def: ModuleDef)
signal module_removed(cell: Vector2i)

var grid := ModuleGrid.new()
var modules: Dictionary = {}  # Vector2i -> ModuleView
var defs: Dictionary = {}  # StringName -> ModuleDef

func _ready() -> void:
	_load_defs()
	_spawn_starting()
	# Camera2D child current = true

func _load_defs() -> void:
	var paths := [
		"res://data/modules/core.tres",
		"res://data/modules/solar.tres",
		"res://data/modules/generator.tres",
		"res://data/modules/battery.tres",
		"res://data/modules/scrap_arm.tres",
		"res://data/modules/purifier.tres",
		"res://data/modules/gun_turret.tres",
		"res://data/modules/leg.tres",
	]
	for p in paths:
		var d: ModuleDef = load(p)
		defs[d.id] = d

func _spawn_starting() -> void:
	place_module(Vector2i(0, 0), &"core", true)
	place_module(Vector2i(1, 0), &"leg", true)
	place_module(Vector2i(-1, 0), &"leg", true)

func place_module(cell: Vector2i, id: StringName, free: bool = false) -> bool:
	var def: ModuleDef = defs[id]
	if not free:
		if not grid.can_place(cell, grid.all_cells().is_empty()):
			return false
		if not RunState.spend_metal(def.metal_cost):
			return false
	else:
		if not grid.place(cell, id):
			return false
		# grid.place already done below for free path — unify carefully
	if not free:
		if not grid.place(cell, id):
			RunState.add_metal(def.metal_cost)  # refund if race
			return false
	var view := preload("res://scenes/run/module_view.tscn").instantiate()
	add_child(view)
	view.setup(cell, def)
	modules[cell] = view
	if def.energy_cap_bonus != 0.0:
		RunState.energy_cap += def.energy_cap_bonus
	if not free:
		RunState.modules_built += 1
	module_added.emit(cell, def)
	return true

func dismantle(cell: Vector2i) -> bool:
	var id := grid.remove(cell)
	if id == &"":
		return false
	var def: ModuleDef = defs[id]
	var view: ModuleView = modules[cell]
	modules.erase(cell)
	view.queue_free()
	RunState.add_metal(int(def.metal_cost * Balance.DISMANTLE_REFUND))
	if def.energy_cap_bonus != 0.0:
		RunState.energy_cap = maxf(Balance.START_ENERGY_CAP, RunState.energy_cap - def.energy_cap_bonus)
		RunState.energy = minf(RunState.energy, RunState.energy_cap)
	module_removed.emit(cell)
	return true

func leg_count() -> int:
	return grid.count_id(&"leg")

func _physics_process(delta: float) -> void:
	if RunState.run_over or RunState.build_mode:
		velocity = Vector2.ZERO
		return
	var dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var speed := Balance.BASE_MOVE_SPEED + Balance.SPEED_PER_LEG * float(leg_count())
	velocity = dir * speed
	move_and_slide()

func sum_energy_produce() -> float:
	var s := 0.0
	for c in modules.keys():
		s += (modules[c] as ModuleView).def.energy_produce
	return s

func sum_energy_consume() -> float:
	var s := 0.0
	for c in modules.keys():
		s += (modules[c] as ModuleView).def.energy_consume
	return s

func get_world_position_of_cell(cell: Vector2i) -> Vector2:
	return global_position + Vector2(cell) * Balance.CELL_SIZE + Vector2(Balance.CELL_SIZE, Balance.CELL_SIZE) * 0.5
```

Fix `place_module` free/paid paths so `grid.place` is called exactly once (clean up during implementation).

**Step 3: Collision** — capsule/circle on machine root for world bounds later; modules can be visual-only for slice.

**Step 4: Manual test**

Run scene: WASD moves machine with 2 legs + core visible as color blocks.

**Step 5: Commit**

```bash
git add scripts/machine scenes/run
git commit -m "feat: machine movement and starting module body"
```

---

### Task 6: World map — bounds, wrecks, repair point

**Files:**
- Create: `scripts/world/wasteland.gd`
- Create: `scripts/world/metal_wreck.gd`
- Create: `scripts/world/repair_point.gd`
- Create: `scenes/run/wasteland.tscn`
- Modify: `run.tscn`

**Step 1: Wasteland**

- `StaticBody2D` walls forming ~2000×2000 box (or ColorRect floor + 4 walls)
- Floor color `#2C3E50`, walls `#1A252F`
- Spawn 8 `MetalWreck` at hand-placed positions
- Spawn 1 `RepairPoint` near map center-north

**Step 2: Metal wreck**

```gdscript
class_name MetalWreck
extends Area2D

@export var remaining: float = 40.0

func harvest(amount: float) -> float:
	var took := minf(amount, remaining)
	remaining -= took
	if remaining <= 0.0:
		queue_free()
	return took
```

Visual: brown square. `monitoring` for machine proximity checks done from HarvestSystem.

**Step 3: Repair point**

Green glowing square `Area2D`, no logic beyond `global_position` and group `repair_point`.

**Step 4: Manual test** — see wrecks and repair point on map; camera follows machine.

**Step 5: Commit**

```bash
git add scripts/world scenes/run
git commit -m "feat: wasteland map with wrecks and repair point"
```

---

### Task 7: Harvest + repair + energy node systems

**Files:**
- Create: `scripts/systems/harvest_system.gd`
- Create: `scripts/systems/repair_system.gd`
- Create: `scripts/systems/energy_node.gd` (Node bridge to RunState)
- Modify: `run.tscn` — add system nodes
- Create: `tests/unit/test_repair_logic.gd` (optional pure function)

**Step 1: Energy node**

Each frame (if not paused/build):
```gdscript
sim.produce = machine.sum_energy_produce()
sim.consume = machine.sum_energy_consume()
sim.energy = RunState.energy
sim.cap = RunState.energy_cap
sim.tick(delta)
RunState.energy = sim.energy
RunState.energy_changed.emit(...)
```

**Step 2: Harvest**

If machine near any wreck (distance < HARVEST_RANGE):
```gdscript
var rate := Balance.HARVEST_RATE
if machine.grid.count_id(&"scrap_arm") > 0:
    rate *= Balance.SCRAP_ARM_MULTIPLIER
# optional: throttle by energy if scrap arms consume
var got := wreck.harvest(rate * delta)
RunState.add_metal(int(got))  # accumulate fractional in float buffer
```

Use internal `metal_buffer` float; when >= 1, add_metal floor.

**Step 3: Repair**

```gdscript
var purifiers := machine.grid.count_id(&"purifier")
if purifiers <= 0:
    return
if machine.global_position.distance_to(repair_point.global_position) > Balance.REPAIR_RANGE:
    return
if energy_sim.throttle <= 0.0:
    return
RunState.repair = minf(100.0, RunState.repair + Balance.REPAIR_RATE * purifiers * delta * energy_sim.throttle)
RunState.repair_changed.emit(RunState.repair)
```

**Step 4: Playtest** — gather metal near wrecks; with free cheats if needed verify repair rises only near point with purifier.

**Step 5: Commit**

```bash
git add scripts/systems scenes/run
git commit -m "feat: harvest, repair, and energy runtime systems"
```

---

### Task 8: Build mode UI

**Files:**
- Create: `ui/build_panel.gd`
- Create: `ui/build_panel.tscn`
- Create: `ui/hud.gd`
- Create: `ui/hud.tscn`
- Create: `scripts/systems/build_system.gd`
- Modify: `machine.gd` / `run_root.gd` for ghost placement

**Step 1: HUD**

Labels bound to RunState signals: Metal, Energy, Core HP, Repair %, Build hint “[B] Build”.

`process_mode = PROCESS_MODE_ALWAYS`

**Step 2: BuildSystem**

```gdscript
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_build") and not RunState.run_over:
		_toggle()

func _toggle() -> void:
	var next := not RunState.build_mode
	RunState.set_build_mode(next)
	get_tree().paused = next
	build_panel.visible = next
```

**Step 3: Build panel**

- List buttons for buildable modules (exclude core)
- Selected def stored
- On map click while build mode: convert world mouse → machine local → cell `Vector2i(floor)`  
- Call `machine.place_module(cell, selected_id)`
- Right-click cell: `machine.dismantle(cell)`
- Ghost preview ColorRect on hovered valid/invalid cell (green/red alpha)

**Step 4: Playtest**

B opens panel, game freezes, place solar + gun, metal decreases, Esc/B closes.

**Step 5: Commit**

```bash
git add ui scripts/systems scenes
git commit -m "feat: build mode panel and module placement"
```

---

### Task 9: Enemies + turrets + wave system

**Files:**
- Create: `scripts/enemy/enemy_base.gd`
- Create: `scenes/run/enemies/sweeper.tscn`
- Create: `scenes/run/enemies/cutter.tscn`
- Create: `scripts/machine/turret_behavior.gd` (or logic inside ModuleView)
- Create: `scripts/systems/wave_system.gd`
- Create: `tests/unit/test_wave_state.gd`

**Step 1: Wave state machine tests**

States: `IDLE` → `PREPARE` → `COMBAT` → `DONE`

```gdscript
func test_threshold_starts_prepare() -> void:
	var w := WaveLogic.new()
	w.on_repair(70.0)
	assert_eq(w.state, WaveLogic.State.PREPARE)

func test_prepare_elapses_to_combat() -> void:
	var w := WaveLogic.new()
	w.force_prepare()
	w.tick(8.0)
	assert_eq(w.state, WaveLogic.State.COMBAT)
```

**Step 2: Enemy base**

```gdscript
# CharacterBody2D, group "enemies"
# target = nearest module world pos (cutter prefers leg cells)
# attack in range: apply damage to ModuleView.hp
# if module hp <= 0: machine.destroy_module(cell) 
# if core: RunState.core_hp -= dmg; if <=0 end_run(false)
```

Sweeper: red circle. Cutter: orange triangle, larger.

**Step 3: WaveSystem**

On PREPARE: show banner “INCOMING — 8s”, keep build allowed (tree paused only in build — wave prepare should NOT global-pause; only build pauses).  
On COMBAT enter: spawn at 4 edge markers: 8 sweepers + 1 cutter.  
When `get_tree().get_nodes_in_group("enemies").is_empty()` and repair >= 100: `RunState.end_run(true)`.  
If repair hits 100 during IDLE: force wave then require clear for win.  
Design rule implementation:

```gdscript
# Win: repair >= 100 AND wave cleared (if wave started). 
# If repair hits 100 before wave, start wave immediately; win after clear.
# If wave cleared but repair < 100, stay in world until repair 100 then win (or start no second wave — slice: one wave only at 70%, win when repair 100 and enemies dead after wave has occurred)
```

**Concrete win rule for slice:**

1. At repair >= 70%: start prepare once.
2. After wave spawned and all enemies dead AND repair >= 100% → win.
3. If enemies dead but repair < 100, player continues repairing; when repair hits 100 → win (no second wave).

**Step 4: Turrets**

Each gun module in `_process`:
- Find nearest enemy in range
- If cooldown ready and `EnergySimulator.try_spend(per_shot)`: deal damage, optional line flash

**Step 5: Playtest** — cheat `RunState.repair = 70`, survive or die.

**Step 6: Commit**

```bash
git add scripts/enemy scripts/systems scripts/machine scenes tests
git commit -m "feat: wave combat, enemies, and turrets"
```

---

### Task 10: Damage, core death, result UI

**Files:**
- Create: `ui/result_modal.gd`
- Create: `ui/result_modal.tscn`
- Modify: `machine.gd` for `apply_damage_to_cell`
- Modify: `run_state.gd` if needed

**Step 1: Damage API**

```gdscript
func apply_damage_to_cell(cell: Vector2i, amount: float) -> void:
	if not modules.has(cell):
		return
	var view: ModuleView = modules[cell]
	if view.def.is_core:
		RunState.core_hp = maxf(0.0, RunState.core_hp - amount)
		RunState.core_hp_changed.emit(RunState.core_hp, RunState.core_hp_max)
		view.hp = RunState.core_hp
		if RunState.core_hp <= 0.0:
			RunState.end_run(false)
		return
	view.hp -= amount
	view.refresh_damage_visual()
	if view.hp <= 0.0:
		_destroy_cell(cell)
```

**Step 2: Result modal**

On `RunState.run_ended(won)`:
- Pause tree
- Show Win/Lose, stats: time, modules_built, metal_spent, core_hp
- Button: Restart → `RunState.reset(); get_tree().reload_current_scene()`

**Step 3: Playtest both endings**

**Step 4: Commit**

```bash
git add ui scripts/machine
git commit -m "feat: damage resolution and run result modal"
```

---

### Task 11: Juice, tutorial hints, balance pass

**Files:**
- Modify: `ui/hud.gd` — objective text
- Modify: `data/balance.gd` — tune after play
- Create: `README.md` — how to run

**Step 1: Objective ladder on HUD**

```
1) Harvest metal from brown wrecks
2) Press B to build power & purifier
3) Repair at the green beacon
4) Survive the purge wave
```

Advance checklist as flags trip.

**Step 2: Light juice**

- Screen flash on wave alert
- Floating “+metal” optional (skip if time)
- Module place blip (pitch-scaled beep via `AudioStreamGenerator` or skip silent)

**Step 3: 15-minute full play balance**

Targets from design:
- First build < 5 min
- Visible growth before wave
- Full loop 10–15 min

Tune: wreck metal totals, START_METAL, enemy count/damage, repair rate.

**Step 4: README**

```markdown
# World Engine (Vertical Slice)

## Run
1. Open folder in Godot 4.3+
2. Play `scenes/main.tscn` (F5)

## Controls
- WASD move | B build | LMB place | RMB dismantle | Esc close

## Tests
godot --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -gexit
```

**Step 5: Commit**

```bash
git add ui data README.md
git commit -m "feat: tutorial hints, balance pass, README"
```

---

### Task 12: Final verification

**Step 1: Run all GUT tests — all PASS**

**Step 2: Fresh playthrough checklist**

- [ ] Boots to wasteland
- [ ] Move + harvest metal
- [ ] Build at least solar, purifier, turret, extra leg
- [ ] Repair progress increases at beacon
- [ ] Wave prepare + combat
- [ ] Turrets shoot / core can die
- [ ] Win and lose both reachable
- [ ] Restart works

**Step 3: Tag commit**

```bash
git tag slice-v0.1
git commit --allow-empty -m "chore: mark vertical slice playable"
```

---

## Execution Notes

- Prefer TDD for `ModuleGrid`, `EnergySimulator`, `WaveLogic`
- Use playtests for scene integration
- Keep YAGNI: no save, no meta, no multiplayer, no multi-region
- If Godot CLI name differs (`godot4`), substitute in all commands
- @superpowers:test-driven-development for logic tasks
- @superpowers:systematic-debugging on failures

## Milestone Map

| Milestone | Tasks | Playable outcome |
|-----------|-------|------------------|
| M1 Scaffold | 1–2 | Project opens |
| M2 Body | 3–5 | Drive a starter machine |
| M3 Economy | 6–8 | Gather & build |
| M4 Combat | 9–10 | Wave + win/lose |
| M5 Polish | 11–12 | Shareable slice |
