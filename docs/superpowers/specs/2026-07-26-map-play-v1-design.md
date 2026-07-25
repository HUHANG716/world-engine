# Map-Play v1 — Densify the World (Approach 1)

**Date:** 2026-07-26  
**Status:** Approved (user)  
**Goal:** Same single scene; make the map denser, more exploratory, more zone-distinct, and challengeful without another module/buff content dump.

## Problems

- Challenge only at beacon 70% waves  
- Map feels small: wrecks clustered near beacons  
- Exploration rewards ≈ metal only  
- Zones differ mostly by tint + enemy table  

## Decisions

| Topic | Choice |
|-------|--------|
| Map size | Keep ~5000×5000; **spread content outward** (effective path length up) |
| Main add | Interest points + zone structure props + visible C toxin pads |
| Discovery | Minimap shows POI only after nearby visit |
| Scope out | Procedural infinite map, multi-scene load, quest trees |

## Zone structure

| Zone | Structure | Rule |
|------|-----------|------|
| A | Open + far wreck rings | Safe tutorial; 1 rich mine optional |
| B | Corridor walls (props) | High-yield wrecks at corridor ends |
| C | Visible toxin polygons | Damage while inside (reuse hazard, make spatial) |
| D | Ring approach markers | Multiple spawn-side approaches (visual) |

## Interest points (POI)

| Type | Interact | Risk | Reward |
|------|----------|------|--------|
| `rich_mine` | Auto harvest boost zone or large wreck | Ambient denser nearby | Metal |
| `outpost` | Enter range → small wave → claim | Combat | +metal or minor run buff |
| `shortcut_gate` | Spend metal to open | Cost | Opens path strip (visual + collision hole) |

Placement: 2–3 per zone, away from beacon centers (~350–900 px).

## Systems

- `scripts/world/poi.gd` + spawn from WorldMap tables  
- `PoiSystem` or logic on POI nodes  
- `ZoneHazardSystem`: optional toxin areas list from WorldMap  
- Minimap: discovered POI dots  

## Acceptance

1. Explore without repairing: ≥3 meaningful go/no-go choices  
2. Four zones legible by structure/rule  
3. Beacon loop still works; ambient cleared on wave prepare  
4. GUT for pure POI/zone helpers if any  
