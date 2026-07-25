# Ambient / Wild Enemies Design

**Date:** 2026-07-25  
**Status:** Approved  
**Goal:** Populate the seamless map with light roaming enemies so exploration is not empty; beacon waves stay separate.

## Rules

1. Per-zone concurrent caps (approx): A 0–2, B 2–4, C 3–5, D 2–4; global hard cap ~10.
2. Refill over time toward cap while machine is in/near zone (or always maintain world counts).
3. **Pause ambient refill** during wave PREPARE and COMBAT (existing enemies may remain).
4. Composition: mostly sweepers; leech from B+; occasional cutter C/D.
5. Optional on death: +1 or +2 metal (low chance or fixed 1) — default **+1 metal** on ambient kill only (tag enemies).
6. Spawn far enough from machine (~400–700 px) to avoid pop-in on top of player.
7. Do not count ambient kills as wave clear (wave clear only checks empty enemies group — **problem**: ambient alive blocks wave clear!).

## Critical: wave clear interaction

Current WaveSystem treats **any** `enemies` group empty as wave clear. Ambient must either:

- **A)** Use group `ambient_enemies` separate from `enemies` for wave logic, but still damage machine; wave combat only spawns into `enemies`, OR  
- **B)** Despawn/clear all ambient when wave enters PREPARE, re-seed after reward.

**Choice: B + separate tracking** — On PREPARE start, queue_free all ambient-tagged; during COMBAT only wave spawns exist; after wave reward advance / back to IDLE, ambient refill resumes. Simplest and avoids wave-clear softlock.

Tag ambient with `is_ambient = true` or group `ambient_enemies` AND still in `enemies` for targeting; on PREPARE clear ambient group only; wave enemies not ambient.

Actually if ambient still in `enemies`, wave clear waits until ambient also dead. So **must** clear ambient on prepare OR exclude ambient from clear check.

**Normative:**  
- Ambient nodes: groups `enemies` + `ambient_enemies`, meta `ambient=true`.  
- Wave clear: only count non-ambient enemies (or clear ambient on PREPARE).  
- **Do both:** clear ambient on PREPARE start; wave clear ignores any leftover ambient.

## System

`AmbientSpawnSystem` node under Run/Systems:
- `_process`: if wave not PREPARE/COMBAT and not run_over/build_mode, maintain counts
- Spawn using existing enemy scenes
- Positions: zone centers ± offsets, away from machine

## Acceptance

- Explore A–D without repairing: see roaming enemies  
- Start beacon wave: ambient cleared; clear wave works without hunting wilds  
- After buff, ambient returns  
- GUT: pure count helpers if any  
