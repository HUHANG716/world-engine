# World Engine — Core Entity Pixel Art Pack

**Date:** 2026-07-25  
**Status:** Approved for generation  
**Milestone:** visual-v0.1 (art only; wiring optional follow-up)  
**Basis:** User chose pack A (core entities), 32×32 top-down pixel, one sprite per module cell, rusted wasteland warm palette.

---

## 1. Goals & non-goals

### Goals

1. Replace the most visible run placeholders (emoji + `Polygon2D`) with a coherent **32×32 top-down pixel** set.
2. One **module = one cell sprite**, matching existing `ModuleGrid` placement.
3. Two enemy sprites that read as threats and do not collide visually with modules.
4. Engine-ready stills: isolated subject, flat keyable background, clean silhouette, no UI text.
5. Deliver named files + `MANIFEST.md` with palette notes and any unfixed defects.

### Non-goals (this pack)

- Zone ground tiles, beacons, wrecks, paths
- HUD / build panel / reward UI chrome
- Animation sheets (idle, walk, fire) — static first; sheets later if style is locked
- Wiring sprites into Godot scenes/scripts (optional follow-up task)
- New gameplay content or module roster expansion

---

## 2. Scope

### Modules (8 × 32×32)

| File stem | Role | Readability cue |
|-----------|------|-----------------|
| `core` | Machine heart | Dense hub, brightest “alive” accent |
| `leg` | Mobility | Limb / tread silhouette |
| `solar` | Passive energy | Panel / sun-catch geometry |
| `generator` | Active energy | Chunkier power plant |
| `battery` | Cap | Blocky cell pack |
| `gun_turret` | Offense | Barrel / hardpoint facing |
| `purifier` | Zone clean | Filter / green accent |
| `scrap_arm` | Harvest | Claw / grabber arm |

### Enemies (2 × 32×32)

| File stem | Fantasy | Readability cue |
|-----------|---------|-----------------|
| `cutter` | Cutting protocol unit | Blade / saw threat shape |
| `sweeper` | Sweeper bot | Broader chassis, colder metal |

### Optional bonus

| File stem | Size | Notes |
|-----------|------|--------|
| `bullet` | 8×8 or 16×16 | Small projectile for turret readability |

### Style anchor (not necessarily shipped in-game)

| File | Purpose |
|------|---------|
| `_style_anchor.png` | Reference frame for edit-chain consistency |

---

## 3. Style contract

| Property | Value |
|----------|--------|
| Medium | Crisp 32×32 pixel art, hard edges, minimal soft AA |
| Camera | True top-down (orthogonal), no heavy perspective |
| Background | Flat single-color key (e.g. pure magenta or green), no ground scene, no cast environment shadow |
| Subject | Centered in cell, readable silhouette at game scale |
| Palette | Rust wasteland warm: oxid orange, iron brown, sand gray, dark olive; function via silhouette + small accents (energy yellow, muzzle red, purify teal) — not full neon |
| Text | Never |
| Consistency | Generate / refine anchor first; further assets style-locked from anchor (edit-chain preferred over fresh unrelated gens) |

### Emotional read

- Modules: scavenged industrial, repairable machine parts
- Enemies: colder, more hostile “clearance protocol” metal; higher threat silhouette

---

## 4. Directory layout

```
assets/sprites/
  modules/
    core.png
    leg.png
    solar.png
    generator.png
    battery.png
    gun_turret.png
    purifier.png
    scrap_arm.png
  enemies/
    cutter.png
    sweeper.png
  fx/
    bullet.png              # if generated
  _style_anchor.png
  MANIFEST.md
```

Godot will create `.import` sidecars on open; do not hand-author them unless needed later.

---

## 5. Generation order

1. Style anchor (core or turret as hero sample, or small collage of contract)
2. Core triangle: `core`, `gun_turret`, `solar`
3. Remaining modules: `leg`, `generator`, `battery`, `purifier`, `scrap_arm`
4. Enemies: `cutter`, `sweeper`
5. Optional: `bullet`
6. Cohesion pass + `MANIFEST.md` (defects honest)

---

## 6. Success criteria

1. All in-scope stills are 32×32 (bullet may be smaller), top-down pixel, shared style.
2. Modules distinguishable as energy / leg / gun / purify / harvest without labels.
3. Enemies distinct from modules (threat shape + cooler/rustier hostility).
4. Keyable flat background; clean silhouette; no baked scenery.
5. Files named as above; `MANIFEST.md` lists inventory, palette, known defects.

---

## 7. Out of scope follow-ups (not blocking this pack)

- Replace `EmojiVisual` / `Polygon2D` body nodes with `Sprite2D` + textures
- Build-panel icons reuse module sprites
- Animation packs per specialist skills (`game-animation-frames`)
- World tiles / UI packs (prior brainstorm options B / C)

---

## 8. Decision log

| Decision | Choice |
|----------|--------|
| Pack priority | A — core entities |
| Style | 16–32px pixel → **32×32** |
| Machine assembly | One 32×32 sprite per module cell |
| Palette mood | Rusted wasteland warm |
| Delivery approach | Style anchor + full module set in one pass |
| Animation | Deferred |
| Engine wiring | Deferred |
