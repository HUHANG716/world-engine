# Corridor Map Network Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the 2×2 quadrant map with a hand-authored multi-route corridor network (plazas + walls) so the world no longer reads as a fixed matrix.

**Architecture:** All layout data lives on `WorldMap` (zone centers, irregular floor polys, wall segments, POIs, toxin, wrecks). `zone_at` becomes nearest-beacon. Minimap and ambient spawn read centers from `WorldMap` instead of hard-coded ±1200 quadrants. Gates are mid-corridor plugs only (no cross-map zone dividers).

**Tech Stack:** Godot 4.3+/4.7, GDScript, GUT

**Spec:** `docs/plans/2026-07-26-corridor-map-design.md`

## Global Constraints

- Single scene; beacon unlock order **A→B→C→D** unchanged
- Multi-route: ≥2 ways toward B/C/D (including long detours); not a single spine
- No seeded/procedural generation this pass (data shape should stay list-friendly for later)
- No repair-rate / wave duration retune this pass
- Outer box stays `MAP_HALF = 3000`
- Chinese labels OK; follow existing wall/POI patterns
- GUT: `godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- Do not break machine spawn in A plaza; update `scenes/run/run.tscn` machine position

## File map

| Path | Role |
|------|------|
| `scripts/world/world_map.gd` | ZONES centers, floor polys, WALL_SEGS, drop dividers, structure/POI/toxin/wrecks |
| `scripts/systems/ambient_spawn_logic.gd` | `zone_at` → nearest WorldMap center |
| `scripts/systems/ambient_spawn_system.gd` | Drop local ZONE_CENTERS; use WorldMap |
| `ui/minimap.gd` | Non-quadrant draw; centers from WorldMap |
| `scripts/world/map_poi.gd` | Gate comment/build: corridor plug only (no world divider dependency) |
| `scenes/run/run.tscn` | Machine start near new A |
| `tests/unit/test_ambient_spawn_logic.gd` | Nearest-center zone tests |
| `tests/unit/test_world_map_layout.gd` | Pure layout invariants (centers asymmetric, helpers) |
| `README.md` | One-line current tag if needed |

## Canonical layout data (use exactly unless playtest blocks)

### Zone centers (beacons)

```gdscript
# Asymmetric — MUST NOT be (±x, ±y) square
{"id": "a", "name": "荒原", "display": "荒原信标", "center": Vector2(-1700, -1500), "color": Color("2C3E50"), "wrecks": 7, "wreck_metal": 26.0},
{"id": "b", "name": "工业", "display": "工业信标", "center": Vector2(1100, -1800), "color": Color("4A3728"), "wrecks": 9, "wreck_metal": 34.0},
{"id": "c", "name": "污染", "display": "污染信标", "center": Vector2(-1800, 900), "color": Color("3D2E4A"), "wrecks": 7, "wreck_metal": 28.0},
{"id": "d", "name": "修复核", "display": "核心信标", "center": Vector2(1600, 1400), "color": Color("3D4A2E"), "wrecks": 6, "wreck_metal": 32.0},
```

### Machine spawn

`scenes/run/run.tscn` → Machine `position = Vector2(-1700, -1350)`

### Corridor graph (for wall placement)

Open plazas ≈ radius 480 around each center.  
Open corridor strips (~200 wide):

| Edge | Axis strip (centerline) | Notes |
|------|-------------------------|--------|
| A–B main | y=-1650, x=-1400→900 | North main |
| A–C main | x=-1750, y=-1200→700 | West main |
| B–D main | x=1400, y=-1500→1200 | East main |
| C–D main | y=1150, x=-1600→1400 | South main |
| Mid B–C | L via (200,-200): B south to (1100,-200) then west to (-1800,-200) then south into C | Long detour |
| A–B short | y=-1500, x=-900→400 | **Paid gate** at (-200,-1500) |
| B–D short | x=1400, y=-400→400 | **Paid gate** at (1400, 100) |
| A N branch | x=-1700, y=-2100→-1900 then open pocket (-2300,-2300) | POI |
| C S branch | pocket (-2400, 1900) | POI |
| D E branch | pocket (2400, 1600) | POI |

Walls = large rects filling bulk between strips; never cover plaza disks or corridor strips. Prefer ~15–30 `_make_wall` / prop blocks over hundreds of tiny pieces.

### Suggested WALL_SEGS (center, size) — adjust if a strip is blocked in play

```gdscript
# Format: Vector2(pos_x, pos_y), Vector2(w, h)
# Central bulk (breaks matrix cross / free diagonal A↔D)
Vector2(0, -800), Vector2(900, 500)
Vector2(0, 400), Vector2(700, 450)
Vector2(-600, -200), Vector2(400, 280)  # leave mid L gaps around y=-200
Vector2(600, -200), Vector2(400, 280)
# Separate A plaza from south junk
Vector2(-900, -900), Vector2(500, 120)
Vector2(-400, -1200), Vector2(140, 400)
# Separate B from west free roam
Vector2(400, -2100), Vector2(120, 350)
Vector2(500, -1400), Vector2(400, 100)
# C east seal (force C–D corridor)
Vector2(-900, 900), Vector2(160, 500)
Vector2(-1100, 500), Vector2(400, 100)
# D west/north seals
Vector2(900, 900), Vector2(200, 400)
Vector2(1200, 500), Vector2(500, 120)
# Outer clutter / force branch shape (optional solid)
Vector2(-2500, 0), Vector2(200, 800)
Vector2(2500, -400), Vector2(200, 900)
Vector2(0, -2600), Vector2(1200, 160)
Vector2(0, 2600), Vector2(1200, 160)
```

**Gate gaps:** At gate positions, do **not** place a continuous wall; leave ~96px gap and let `MapPoi` shortcut_gate fill the plug (same as today).

### Floor polygons (visual only, irregular)

Replace four equal quads with four coarse polys that cover each plaza + half of adjacent corridors (need not tile perfectly; slight overlap OK; gaps show dark void or a neutral base poly full-map under zones).

Example A poly (approximate):

```gdscript
PackedVector2Array([
	Vector2(-2800, -2800), Vector2(-900, -2800), Vector2(-700, -900),
	Vector2(-1200, -700), Vector2(-2800, -900)
])
```

B/C/D: similar organic blobs around their centers (implementer draws 5–8 verts each). Prefer one full-map dim base floor + four tint polys on top.

### POI_DEFS

```gdscript
{"type": "rich_mine", "zone": "a", "pos": Vector2(-2300, -2300), "label": "荒原高危矿"},
{"type": "outpost", "zone": "a", "pos": Vector2(-1200, -2300), "label": "前哨废站"},
{"type": "elite_cache", "zone": "a", "pos": Vector2(-2400, -1000), "label": "荒原机密箱", "reward": 55},
{"type": "shortcut_gate", "zone": "b", "pos": Vector2(-200, -1500), "label": "营地-工业捷径闸", "cost": 28, "axis": "h"},
{"type": "rich_mine", "zone": "b", "pos": Vector2(2100, -2300), "label": "工业高产堆"},
{"type": "outpost", "zone": "b", "pos": Vector2(1900, -1300), "label": "锈蚀车间"},
{"type": "elite_cache", "zone": "b", "pos": Vector2(2300, -1600), "label": "工业黑库", "reward": 65},
{"type": "shortcut_gate", "zone": "c", "pos": Vector2(-900, 200), "label": "中环捷径闸", "cost": 32, "axis": "v"},
{"type": "rich_mine", "zone": "c", "pos": Vector2(-2400, 1900), "label": "污染矿脉"},
{"type": "outpost", "zone": "c", "pos": Vector2(-1100, 1900), "label": "毒雾哨所"},
{"type": "elite_cache", "zone": "c", "pos": Vector2(-2400, 500), "label": "污染禁品库", "reward": 70},
{"type": "shortcut_gate", "zone": "d", "pos": Vector2(1400, 100), "label": "工业-核心捷径闸", "cost": 36, "axis": "v"},
{"type": "rich_mine", "zone": "d", "pos": Vector2(2400, 2100), "label": "核心外矿"},
{"type": "outpost", "zone": "d", "pos": Vector2(1000, 2200), "label": "终局前站"},
{"type": "elite_cache", "zone": "d", "pos": Vector2(2400, 900), "label": "终局协议箱", "reward": 80},
```

### Toxin (C corridor + inner cut)

```gdscript
Rect2(-2100, 600, 420, 360),
Rect2(-1600, 1000, 380, 280),  # on/near C–D approach
Rect2(-2000, 1400, 300, 260),
Rect2(-1200, 700, 240, 220),   # hazard shortcut off safe ring
```

### Zone structure props

- **B maze:** relative to B center `(1100,-1800)` — keep denser corridor props from current `_add_zone_structure` B block, retargeted offsets  
- **A markers:** light non-solid near A  
- **D ring:** chokepoint stubs around D center at ~420 radius (same loop as now)

### Wrecks

Keep per-zone counts/metal; offsets still from `WRECK_OFFSETS` around **new** centers. Clamp wreck positions to stay inside map (±MAP_HALF - 80).

---

### Task 1: `zone_at` nearest center + layout pure helpers (TDD)

**Files:**
- Modify: `scripts/systems/ambient_spawn_logic.gd`
- Modify: `scripts/world/world_map.gd` (ZONES centers only first if needed for compile)
- Modify: `tests/unit/test_ambient_spawn_logic.gd`
- Create: `tests/unit/test_world_map_layout.gd`

**Interfaces:**
- Consumes: `WorldMap.ZONES` with `id` + `center`
- Produces: `AmbientSpawnLogic.zone_at(pos: Vector2) -> String` nearest center by distance squared
- Produces: `WorldMap.zone_center(id: String) -> Vector2` static helper
- Produces: `WorldMap.centers_are_asymmetric() -> bool` pure check for tests (optional static)

- [ ] **Step 1: Write failing tests**

```gdscript
# tests/unit/test_ambient_spawn_logic.gd — replace test_zone_at_quadrants
func test_zone_at_nearest_center() -> void:
	var a: Vector2 = WorldMap.zone_center("a")
	var b: Vector2 = WorldMap.zone_center("b")
	assert_eq(AmbientSpawnLogic.zone_at(a), "a")
	assert_eq(AmbientSpawnLogic.zone_at(b), "b")
	assert_eq(AmbientSpawnLogic.zone_at(a + Vector2(40, 40)), "a")
	# Midpoint bias: slightly closer to a
	var mid := (a + b) * 0.5
	var toward_a := mid.lerp(a, 0.1)
	assert_eq(AmbientSpawnLogic.zone_at(toward_a), "a")

# tests/unit/test_world_map_layout.gd
extends GutTest

func test_centers_not_axis_square() -> void:
	var pts: Array[Vector2] = []
	for z in WorldMap.ZONES:
		pts.append(z["center"] as Vector2)
	# Reject old layout exactly
	assert_false(pts.has(Vector2(-1200, -1200)))
	assert_false(pts.has(Vector2(1200, -1200)))
	# Not a symmetric ±x±y set
	var xs := {}
	for p in pts:
		xs[p.x] = true
	# Four distinct x or y values expected (asymmetric)
	assert_gt(pts[0].distance_to(pts[1]), 500.0)

func test_zone_center_helper() -> void:
	assert_eq(WorldMap.zone_center("a"), WorldMap.ZONES[0]["center"])
```

- [ ] **Step 2: Run — expect FAIL**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_ambient_spawn -gexit
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gprefix=test_world_map_layout -gexit
```

- [ ] **Step 3: Implement ZONES centers + helpers + zone_at**

```gdscript
# WorldMap
static func zone_center(id: String) -> Vector2:
	for z in ZONES:
		if str(z["id"]) == id:
			return z["center"] as Vector2
	return Vector2.ZERO

# AmbientSpawnLogic.zone_at
static func zone_at(pos: Vector2) -> String:
	var best_id := "a"
	var best_d := INF
	for z in WorldMap.ZONES:
		var c: Vector2 = z["center"] as Vector2
		var d := pos.distance_squared_to(c)
		if d < best_d:
			best_d = d
			best_id = str(z["id"])
	return best_id
```

Update `ZONES` centers to canonical values above (wreck counts unchanged).

- [ ] **Step 4: Run tests — expect PASS**

- [ ] **Step 5: Commit**

```bash
git add scripts/world/world_map.gd scripts/systems/ambient_spawn_logic.gd tests/unit/test_ambient_spawn_logic.gd tests/unit/test_world_map_layout.gd
git commit -m "feat: zone_at by nearest beacon; asymmetric zone centers"
```

---

### Task 2: Wall corridor network + remove quadrant dividers

**Files:**
- Modify: `scripts/world/world_map.gd` (`_build_map`, remove/replace `_add_zone_dividers`, add `WALL_SEGS`, floors, paths)

**Interfaces:**
- Produces: map with outer walls + `WALL_SEGS` + no AB/AC/BD cross dividers
- Produces: irregular zone floor polys (visual)
- Path strips optional: draw along main corridor centerlines for readability

- [ ] **Step 1: Replace `_add_zones` quads** with base floor + 4 irregular polys (canonical section).

- [ ] **Step 2: Remove `_add_zone_dividers` call** (and functions if unused).

- [ ] **Step 3: Add `WALL_SEGS` const + `_add_corridor_walls()`** looping `_make_wall`.

- [ ] **Step 4: Retarget `_add_paths`** to corridor pairs between new centers (A–B, A–C, B–D, C–D, mid stub). Drop old ±1200 rectangle ring only.

- [ ] **Step 5: Retarget `_add_zone_structure`** using `zone_center` for A/B/D props.

- [ ] **Step 6: Manual sanity** — run main scene, drive A plaza; confirm not sealed; corridors visible.

- [ ] **Step 7: Commit**

```bash
git add scripts/world/world_map.gd
git commit -m "feat: corridor wall network replaces quadrant dividers"
```

---

### Task 3: POI, toxin, wrecks, machine spawn

**Files:**
- Modify: `scripts/world/world_map.gd` — `POI_DEFS`, `TOXIN_RECTS`, wreck clamp
- Modify: `scenes/run/run.tscn` — machine position
- Modify: `scripts/world/map_poi.gd` — update gate comment; ensure plug still ~96px (no divider dependency)

**Interfaces:**
- Gates sit on short-corridor gaps with matching `axis`
- POIs on branches not sole beacon choke

- [ ] **Step 1: Paste canonical `POI_DEFS` + `TOXIN_RECTS`.**

- [ ] **Step 2: In `_spawn_wrecks`, after position set:**

```gdscript
var half := MAP_HALF - 80.0
wreck.position.x = clampf(wreck.position.x, -half, half)
wreck.position.y = clampf(wreck.position.y, -half, half)
```

- [ ] **Step 3: Set machine position** `Vector2(-1700, -1350)` in `run.tscn`.

- [ ] **Step 4: Gate comment cleanup** in `map_poi.gd` `_build_gate_barrier` — document corridor plug, not world divider.

- [ ] **Step 5: Play smoke** — open A–B short gate; walk C toxin; claim one branch POI.

- [ ] **Step 6: Commit**

```bash
git add scripts/world/world_map.gd scripts/world/map_poi.gd scenes/run/run.tscn
git commit -m "feat: retarget POIs toxin wrecks and spawn for corridor map"
```

---

### Task 4: Minimap + ambient spawn centers

**Files:**
- Modify: `ui/minimap.gd`
- Modify: `scripts/systems/ambient_spawn_system.gd`

**Interfaces:**
- No hard-coded ±1200 centers
- Minimap must not draw 2×2 equal quadrants as primary read

- [ ] **Step 1: ambient_spawn_system** — replace `ZONE_CENTERS` const with:

```gdscript
func _zone_center(zone_id: String) -> Vector2:
	return WorldMap.zone_center(zone_id)
```

Use in `_pick_spawn_pos`. Widen clamp to `MAP_HALF - 100` if needed (`WorldMap.MAP_HALF`).

- [ ] **Step 2: minimap** — remove equal quad fill + cross lines. Draw:
  - dark background
  - for each zone: soft circle or small poly at `_world_to_map(WorldMap.zone_center(id))` with `ZONE_COLORS`
  - beacons from `WorldMap.zone_center` (delete `ZONE_CENTERS` const)
  - keep fog/player/POI logic

- [ ] **Step 3: Run full GUT**

```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

Expected: all pass.

- [ ] **Step 4: Commit**

```bash
git add ui/minimap.gd scripts/systems/ambient_spawn_system.gd
git commit -m "feat: minimap and ambient spawn follow WorldMap centers"
```

---

### Task 5: README + route acceptance pass

**Files:**
- Modify: `README.md` (current tag line)

- [ ] **Step 1: Update tag** e.g. `corridor-map` — multi-route plazas, not 2×2 matrix.

- [ ] **Step 2: Acceptance checklist (manual)**

  1. Minimap/top-down ≠ chessboard  
  2. From A reach B two ways (main north vs paid short)  
  3. From B/C reach D two ways (main vs mid detour / gates)  
  4. F3 TP A/B/C/D lands near beacons  
  5. No soft-lock pocket  
  6. GUT green  

- [ ] **Step 3: If a corridor is blocked or soft-lock found**, nudge WALL_SEGS only; do not revert to quadrants.

- [ ] **Step 4: Commit**

```bash
git add README.md scripts/world/world_map.gd
git commit -m "docs: tag corridor multi-route map as current layout"
```

---

## Self-review

| Spec item | Task |
|-----------|------|
| Wall-defined multi-route network | T2 |
| Asymmetric plazas/beacons | T1 + T2 |
| Gates mid-corridor | T3 |
| zone_at non-quadrant | T1 |
| Minimap not 2×2 | T4 |
| POI branches | T3 |
| No procedural this pass | respected |
| Future random hook (list data) | WALL_SEGS / POI_DEFS tables |
| Machine spawn A | T3 |
| Tests | T1, T4 |

No TBD placeholders. Exact centers/POIs/walls provided; implementer may micro-nudge walls if collision fails acceptance, not redesign topology.
