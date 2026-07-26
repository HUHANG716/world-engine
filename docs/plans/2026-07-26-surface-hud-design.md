# Surface HUD + Dev Verbose Status

- **Date:** 2026-07-26
- **Status:** approved
- **Preference:** Development phase — show as much live state as practical on HUD (not minimal polish UI).

## Goals

1. Player always knows **zone + surface type + mechanical effects** under the machine.
2. End confusion between decorative green and real toxin pads.
3. Dev-friendly status strip: extra live fields when useful (energy net already exists; surface/corridor/plaza explicit).

## Surface kinds

| id | Meaning |
|----|---------|
| `toxin` | Inside toxin pad (base rect or grown) |
| `corridor` | Inside corridor walk band |
| `plaza` | Within PLAZA_RADIUS of a zone center |
| `open` | Walkable-ish open field / other |

## Implementation

- `WorldMap` or pure helper: `surface_at(pos) -> {surface, zone_id, ...}`
- `ZoneHazardSystem.query_at` merges toxin effects + surface label
- HUD status strip: `区 X | 地表 … | 污染/效果 | …` verbose

## Non-goals

- Foot floating labels
- Balance retune of toxin
- Shipping-minimal UI hide flags (defer until release polish)
