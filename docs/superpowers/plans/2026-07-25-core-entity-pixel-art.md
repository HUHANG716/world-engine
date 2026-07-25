# Core Entity Pixel Art Pack — Generation Plan

> **For agentic workers:** Execute task-by-task. Image generation uses Imagine (`image_gen` / `image_edit`) + game-asset-core discipline. No gameplay code in this plan.

**Goal:** Deliver a cohesive 32×32 top-down rust-wasteland pixel set for 8 modules, 2 enemies, optional bullet, plus style anchor and MANIFEST.

**Architecture:** Generate a style-locked anchor first; derive all modules and enemies via `image_edit` from that anchor (or tight sibling edits). Place final files under `assets/sprites/` per the design spec. Verify each still by blind describe → checklist.

**Tech Stack:** Grok Imagine (`image_gen`, `image_edit`), PIL/ffmpeg only if needed for crop/key, Godot project asset paths (no scene wiring).

## Global Constraints

- 32×32 pixel art, true top-down, hard edges
- Flat single-color keyable background (prefer solid magenta `#FF00FF` or pure green)
- Isolated subject, centered, clean silhouette, no ground scene, no text
- Rust wasteland warm palette + small function accents
- One file per asset, names exact from spec
- Spec: `docs/superpowers/specs/2026-07-25-core-entity-pixel-art-design.md`

---

### Task 1: Directories + style anchor

**Files:**
- Create: `assets/sprites/modules/`, `enemies/`, `fx/`
- Create: `assets/sprites/_style_anchor.png`

- [ ] **Step 1:** Create directory tree under `assets/sprites/`
- [ ] **Step 2:** `image_gen` style anchor — 32×32-feel top-down rust module sample (core-like), flat key bg, pixel game sprite
- [ ] **Step 3:** Blind-read and pass/fail against style contract; one retry if needed
- [ ] **Step 4:** Save as `assets/sprites/_style_anchor.png`

---

### Task 2: Core triangle modules

**Files:**
- Create: `assets/sprites/modules/core.png`, `gun_turret.png`, `solar.png`

- [ ] **Step 1:** Edit-chain from anchor → `core`
- [ ] **Step 2:** Edit-chain → `gun_turret` (barrel readable)
- [ ] **Step 3:** Edit-chain → `solar` (panel readable)
- [ ] **Step 4:** Verify distinct silhouettes; retry once per failure max

---

### Task 3: Remaining modules

**Files:**
- Create: `leg.png`, `generator.png`, `battery.png`, `purifier.png`, `scrap_arm.png`

- [ ] **Step 1–5:** Edit-chain each from anchor/core; teal accent on purifier; claw on scrap_arm; limb on leg
- [ ] **Step 6:** Cohesion glance across all 8 modules

---

### Task 4: Enemies + optional bullet

**Files:**
- Create: `assets/sprites/enemies/cutter.png`, `sweeper.png`
- Create: `assets/sprites/fx/bullet.png` (optional)

- [ ] **Step 1:** Edit-chain hostile cooler/rustier `cutter` (blade threat)
- [ ] **Step 2:** `sweeper` broader bot chassis
- [ ] **Step 3:** Small `bullet` projectile still
- [ ] **Step 4:** Confirm enemies ≠ module family

---

### Task 5: MANIFEST + commit

**Files:**
- Create: `assets/sprites/MANIFEST.md`

- [ ] **Step 1:** Write inventory, palette, known defects
- [ ] **Step 2:** Copy/finalize all PNGs into target paths (resize/crop if generator oversize — note true pixel size in MANIFEST)
- [ ] **Step 3:** `git add` assets + plan; commit

**Note:** If generator cannot emit native 32×32, deliver largest crisp pixel still and document actual resolution; prefer nearest-neighbor downscale to 32×32 via PIL when clean.
