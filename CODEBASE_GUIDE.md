# Codebase Guide: Odin Raylib Gun & Bullet Simulation Sandbox

This guide explains how the project is organized, how the game loop works, and where to look when you want to change something.

**Start here if you're lost:** read `main.odin` first (it's ~90 lines). It only calls functions from other files — it doesn't contain game logic itself.

---

## Quick mental model

This is a **top-down 2D sandbox** where you walk around a Tiled map, shoot guns, hit NPCs and target dummies, drive a car, and watch physics effects (casings, blood, smoke).

Everything is in `package main` — all `.odin` files share one namespace, so any file can call any procedure or access any global without imports between your own files.

---

## File map

| File | What it does | Look here when you want to… |
| :--- | :--- | :--- |
| [`main.odin`](main.odin) | Window setup + game loop (update → render) | Understand the overall flow |
| [`types.odin`](types.odin) | Structs and enums (`Player`, `NPC`, `Gun`, etc.) | Add a field to an entity |
| [`constants.odin`](constants.odin) | Numbers: speeds, pool sizes, scale factors | Tune gameplay feel |
| [`globals.odin`](globals.odin) | Live game state: player, NPCs, bullet pools | See what's stored globally |
| [`init.odin`](init.odin) | Load guns, spawn NPCs/player/car/targets, reset (R key) | Change startup or weapon stats |
| [`input.odin`](input.odin) | WASD movement, weapon keys 1–4, reset key | Add a new key binding |
| [`camera.odin`](camera.odin) | Camera follow + mouse aim in world space | Change zoom or aiming |
| [`player.odin`](player.odin) | On-foot movement, drawing the stick-figure + gun | Change player look or movement |
| [`car.odin`](car.odin) | Enter/exit car (E), driving, drift smoke/skids | Change car behavior |
| [`combat.odin`](combat.odin) | Shooting, recoil, bullets, casings, hit detection | Change guns, damage, bullets |
| [`weapons.odin`](weapons.odin) | `spawn_bullet` and `spawn_casing` (creation only) | Change how projectiles spawn |
| [`npc.odin`](npc.odin) | NPC AI state machine, collisions, drawing | Change NPC behavior |
| [`targets.odin`](targets.odin) | Shooting-range dummy targets | Change target dummies |
| [`particles.odin`](particles.odin) | Spawning sparks, smoke, blood, skid marks | Add new visual effects |
| [`effects.odin`](effects.odin) | Updating + drawing particles, blood pools, shadows | Change effect lifetime/look |
| [`hud.odin`](hud.odin) | Top bar, weapon selector, help text | Change on-screen UI |
| [`helpers.odin`](helpers.odin) | Direction math, map collision checks, spawn positions | Reuse utility math |
| [`map.odin`](map.odin) | Load `road.tmj`, build wall colliders, draw tiles | Change map loading/collision |

---

## The game loop (one frame)

`main.odin` runs this every frame (~60 FPS):

```
1. INPUT        → weapon switch, reset, WASD, car enter/exit
2. MOVEMENT     → player on foot OR car driving
3. DRIFT        → skid marks + smoke when car turns sharply
4. CAMERA+AIM   → follow player/car, convert mouse to world angle
5. COMBAT       → shoot, recoil, animate gun, update casings & bullets
6. NPCs         → AI state machine, then push entities apart
7. TARGETS      → hit timers, respawn countdown
8. PARTICLES    → sparks/smoke/blood physics
9. RENDER       → map → decals → shadows → entities → HUD
```

### Per-frame event flag

`gunshot_fired_this_frame` (in `globals.odin`) is set to `false` at the start of each frame. When you shoot, `combat.odin` sets it to `true` and records `gunshot_origin`. NPCs check this flag to decide whether to flee.

---

## Data structures (the important ones)

### `Gun` — weapon definition
Defined in `types.odin`, filled in `init.odin → load_guns()`.

| Field | Meaning |
| :--- | :--- |
| `fire_rate` | Seconds between shots |
| `bullet_speed` | Projectile velocity |
| `recoil_force` | How far the gun kicks back |
| `damage` | HP removed per hit |
| `auto_fire` | Hold mouse to spray (AK, MP5) vs click per shot (Glock, Revolver) |
| `muzzle_offset` | Where bullets exit (relative to player position) |
| `chamber_offset` | Where casings eject from |

### `NPC` — AI character
Each NPC has a `state` (`Idle`, `Walking`, `Gathering`, `Fleeing`) and timers that drive transitions. See the state machine section below.

### Object pools (no heap allocation during gameplay)
Bullets, casings, particles, and blood spots use **fixed-size arrays** in `globals.odin`:

```
bullets:     [MAX_BULLETS]Bullet      — find first inactive slot to reuse
casings:     [MAX_CASINGS]Casing     — ring buffer when full (oldest dropped)
particles:   [MAX_PARTICLES]Particle — find first inactive slot
blood_spots: [MAX_BLOOD]BloodSpot    — ring buffer when full
```

`casing_count` tracks how many casings are on the ground. Bullets use an `active` bool per slot instead of a count.

---

## NPC AI state machine

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Walking: timer expires
    Idle --> Gathering: 30% chance + nearby idle partner
    Walking --> Idle: timer expires or hits wall
    Gathering --> Idle: chat timer expires
    Idle --> Fleeing: gunshot nearby
    Walking --> Fleeing: gunshot nearby
    Gathering --> Fleeing: gunshot nearby
    Fleeing --> Idle: far from player + calm timer
```

| State | Behavior |
| :--- | :--- |
| **Idle** | Stand still. After 1–4 s, either wander or (30% chance) walk toward another idle NPC to chat. |
| **Walking** | Move in a random cardinal direction. Reverse if hitting a wall. |
| **Gathering** | Walk toward partner, face them, show `...` above head. |
| **Fleeing** | Run away from player. Show red `!`. Calm down once far enough away. |

**Flee triggers:**
- Gun fired within `NPC_FLEE_TRIGGER` (280 px) — checked in `npc.odin`
- Bullet passes within `BULLET_FEAR_DIST` (120 px) — checked in `combat.odin`

All flee logic goes through `scare_npc()` in `combat.odin`, which also breaks up gathering partnerships.

---

## Combat pipeline

When you click (or hold for auto weapons):

1. `handle_shooting()` — checks cooldown, fires if allowed
2. `spawn_bullet()` — places bullet at barrel, sets velocity along aim angle
3. `spawn_casing()` — ejects shell with random spin and upward velocity
4. Muzzle effects — `spawn_spark_burst()` + `spawn_muzzle_smoke()`
5. Recoil — pushes `recoil_offset` and `recoil_rot` (recovered each frame by `update_recoil()`)

Each frame, `update_bullets()` moves active bullets and checks hits in order:
1. NPCs (damage, knockback, blood, death)
2. Map wall colliders (sparks)
3. Target dummies (shake, respawn)

---

## Map & collision

- Map file: `road.tmj` (50×50 tiles, 16×16 px each → 800×800 world)
- `map.odin` parses the JSON, loads tile textures, and builds `game_map.colliders` (AABB rectangles)
- `is_in_map_collider()` in `helpers.odin` does circle-vs-AABB — used for player, car, and NPC movement
- `get_valid_spawn_pos()` tries up to 500 random points to find a non-colliding spawn

---

## Car system

- Press **E** near the car to enter (`car.occupied = true`)
- While driving: WASD moves the car, player position syncs to car (player is hidden)
- Sharp turns at speed trigger drift smoke + skid marks (`car.odin`)
- Press **E** again to exit — tries 4 positions around the car front

---

## Rendering layers (back to front)

Inside `BeginMode2D(camera)` (world space):

1. Tiled map (`draw_map`)
2. Blood pools on ground
3. Skid marks
4. Entity shadows
5. Target dummies
6. NPCs
7. Car
8. Spent casings
9. Bullets + tracers
10. Particles (sparks, smoke, blood)
11. Player body + gun (only when not in car)

Outside camera (screen space):

- Crosshair
- HUD (weapon bar, stats, controls)

---

## Controls

| Input | Action |
| :--- | :--- |
| **WASD / Arrows** | Move / drive |
| **Mouse** | Aim |
| **Left Click / Space** | Shoot |
| **E** | Enter / exit car |
| **1 – 4** | Switch weapon |
| **R** | Reset (clear blood/casings, respawn NPCs & player) |
| **ESC** | Quit |

---

## Common "where do I change X?" guide

| I want to… | File | What to edit |
| :--- | :--- | :--- |
| Add a 5th gun | `init.odin` | `load_guns()` + increase `guns: [4]Gun` in `globals.odin` |
| Make NPCs flee less | `constants.odin` | Lower `NPC_FLEE_TRIGGER` or `BULLET_FEAR_DIST` |
| Change player speed | `constants.odin` | `PLAYER_SPEED` |
| Make bullets do more damage | `init.odin` | `damage` field in `load_guns()` |
| Add a new particle effect | `particles.odin` | New `spawn_*` proc, call from wherever needed |
| Change map | Replace `road.tmj` | Regenerate colliders if layout changes |
| Add a new key | `input.odin` | New `rl.IsKeyPressed` check |
| Change window size | `constants.odin` | `SCREEN_WIDTH`, `SCREEN_HEIGHT` |

---

## Build & run

```bash
odin build . -out:gun_sim
./gun_sim
```

Requires Odin compiler and a graphics environment (X11/OpenGL).

---

## Architecture diagram

```mermaid
flowchart TD
    subgraph init [Startup — runs once]
        A[load_guns] --> B[load_map]
        B --> C[init_npcs / player / car / targets]
    end

    subgraph loop [Every frame]
        D[input.odin] --> E{car.occupied?}
        E -->|yes| F[car.odin]
        E -->|no| G[player.odin]
        F --> H[camera.odin]
        G --> H
        H --> I[combat.odin]
        I --> J[npc.odin]
        J --> K[targets.odin + effects.odin]
        K --> L[Render all draw_* procs + hud.odin]
    end

    init --> loop
```

---

## Tips for reading the code

1. **Follow `main.odin` top to bottom** — each line maps to one system file.
2. **Globals are intentional** — this is a small game; everything shares `player`, `npcs`, `bullets`, etc. from `globals.odin`.
3. **`sc()` and `font_sc()`** scale values by `ENTITY_SCALE` (0.4) so art designed at one size fits the zoomed camera.
4. **Z-axis is fake** — casings and particles use a `z` field for visual height; it's subtracted from Y when drawing, not real 3D.
5. **NPC textures are shared** — loaded once in `load_npc_textures()`, copied into each NPC struct (just references to the same GPU textures).
