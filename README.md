# World Engine (Vertical Slice)

Godot 4 top-down roguelike prototype: pilot a modular machine, build, repair, survive one purge wave.

## Requirements
- Godot 4.3+ (tested 4.7)

## Run
1. Open this folder in Godot
2. Play (F5) — main scene `scenes/main.tscn`

## Controls
- WASD — move
- B — build mode (pauses)
- LMB — place module
- RMB — dismantle
- Esc — close build

## Goal
Gather metal → build power, purifier, turrets → repair at green beacon to 100% → survive the wave.

## Tests
```bash
godot --path . --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```
