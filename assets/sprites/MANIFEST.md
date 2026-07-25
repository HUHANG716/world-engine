# World Engine — Core Entity Pixel Pack (visual-v0.1)

**Generated:** 2026-07-25  
**Style:** Rust wasteland warm · top-down industrial pixel · magenta keyed → transparent PNG  
**Spec:** `docs/superpowers/specs/2026-07-25-core-entity-pixel-art-design.md`

## Recommended engine sizes

| Role | Path prefix | Size | Filter in Godot |
|------|-------------|------|-----------------|
| **Primary (readable)** | `modules/`, `enemies/` | **64×64** | `texture_filter = nearest` |
| Projectile | `fx/bullet.png` | **32×32** | nearest |
| Optional tiny pack | `32/` | 32×32 | nearest (detail collapses — use only if you want chunky blobs) |
| Masters | `_hires/` | ~800–1000px | source for re-export / marketing |

Spec asked for native 32×32 cells. Generator art is high-detail pixel-illustration; nearest-neighbor to 32px loses function silhouettes. **64×64 is the ship default**; 32px pack kept for experiments.

## Inventory

### Modules (`assets/sprites/modules/`)

| File | Role | Read cue |
|------|------|----------|
| `core.png` | Heart | Circular bolted ring, bright amber center |
| `gun_turret.png` | Offense | Square base, barrel + red muzzle |
| `solar.png` | Passive energy | Dark PV grid, gold glints |
| `leg.png` | Mobility | Square deck, limb/foot pods left-right |
| `generator.png` | Active energy | Chunk engine block, amber vents |
| `battery.png` | Cap | Cell rows, yellow charge bars |
| `purifier.png` | Cleanse | Hex frame, teal ring / vents |
| `scrap_arm.png` | Harvest | Claw grabber on square plate |

### Enemies (`assets/sprites/enemies/`)

| File | Role | Read cue |
|------|------|----------|
| `cutter.png` | Cutting unit | Saw blade center, red ports, colder iron |
| `sweeper.png` | Sweeper bot | Blue-gray disc, red eye, side brushes + treads |

### FX

| File | Size | Notes |
|------|------|--------|
| `fx/bullet.png` | 32×32 | Amber energy slug |

### Meta

| File | Notes |
|------|--------|
| `_style_anchor.png` | Style lock sample (64px) |
| `_hires/*` | Transparent masters |
| `32/*` | Optional 32px nearest pack |

## Palette (approx)

- Iron / rust browns, sand gray plating  
- Energy amber / gold  
- Purify teal  
- Enemy cooler blue-gray + red threat accents  
- Background removed (was pure magenta key)

## Known defects

1. **Not true 1-bit 32px game pixels.** Art is detailed “pixel illustration”; at 64px it reads; at 32px it muddies.  
2. **`sweeper`** still slightly front-elevated (treads at bottom of disc) rather than pure flat orthographic.  
3. **`bullet`** reads more like a glowing capsule/candle than a tiny tracer.  
4. **Detail density** across modules is high — when placed on a dense grid they may compete; consider a later pass for flatter 32px redesigns drawn for that size.  
5. ~~**No Godot wiring**~~ — wired 2026-07-25 via `SpriteCatalog` + `ModuleView` / `EnemyBase` / `Bullet` / build panel icons.

## Engine wiring

| Consumer | Behavior |
|----------|----------|
| `scripts/util/sprite_catalog.gd` | Path resolve + nearest fit; PNG load fallback |
| `ModuleView` | `res://assets/sprites/modules/<id>.png` in cell; emoji fallback |
| `EnemyBase` | `sprite_kind` → `enemies/<kind>.png` |
| `Bullet` | `fx/bullet.png` |
| Build panel | button `icon` from module texture |
| Project | canvas default texture filter = nearest |

## Next (optional)

1. Animation sheets (`game-animation-frames`).  
2. World tiles / UI packs (brainstorm B/C).  
3. Dedicated 32px redesign if dense grid needs flatter icons.