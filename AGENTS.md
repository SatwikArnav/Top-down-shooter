# AGENTS.md

Guidance for AI agents working in this repository.

## Project overview

Single native desktop game: **Odin Raylib Gun & Bullet Simulation Sandbox** (`gun_sim`). No backend, database, or package manager. See `README.md` and `CODEBASE_GUIDE.md` for gameplay and code layout.

## Cursor Cloud specific instructions

### Prerequisites (system-level, not in update script)

- **Odin compiler** at `/usr/local/bin/odin` (installed from [Odin releases](https://github.com/odin-lang/Odin/releases))
- **Graphics stack**: X11 display (`DISPLAY` is set in Cloud Agent VMs) plus OpenGL
- **Build libraries**: `clang`, `libgl1-mesa-dev`, `libx11-dev`, `libxrandr-dev`, `libxi-dev`, `libxcursor-dev`, `libxinerama-dev`

### Build

From repo root (`/workspace`):

```bash
odin build . -out:gun_sim
```

There is no separate lint or automated test suite. Use `odin build` as the compile check.

### Run

Must run from repo root so relative asset paths resolve:

```bash
./gun_sim
```

Window title: **Odin Raylib - Gun & Bullet Simulation Sandbox**.

### Pre-built binaries

Committed `gun_sim` / `test_map_build` binaries may require **GLIBC 2.43+**. On Ubuntu 24.04 (GLIBC 2.39), rebuild from source instead of running the committed binary.

### End-to-end smoke test

1. Build: `odin build . -out:gun_sim`
2. Launch `./gun_sim` (needs a graphical display)
3. Verify: WASD movement, mouse aim, shoot (LMB / Space), weapon keys `1`–`4`, `R` clears casings, `E` enter/exit car, `ESC` quits

### Controls reference

See `README.md` for full control list.
