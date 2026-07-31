# Odin Raylib 2D Gun & Bullet Simulation Sandbox

An interactive 2D physics and weapon shooting sandbox built in **Odin** using `vendor:raylib`.

## Features
- **360° Mouse Aiming & Smart Flipping**: The weapon rotates smoothly toward the mouse cursor and automatically flips vertically when aiming left to stay right-side-up.
- **Weapon Recoil & Muzzle Flashes**: Animated firing sprite sheets with procedurally damped recoil kickback and spark particle bursts.
- **Animated Bullet Projectiles**: Flying pixel-art bullets with animated frames, high-speed movement, and target impact collisions.
- **Realistic Ground Bullet Casings**: Spent shell casings eject from the gun's chamber, spin in mid-air, bounce off the ground floor, and pile up on the floor.
- **4 Selectable Weapons**:
  - `1`: Glock P80 (Semi-automatic pistol)
  - `2`: AK-47 (Full-automatic assault rifle)
  - `3`: MP5A3 (High rate-of-fire submachine gun)
  - `4`: Revolver Colt .45 (Heavy caliber handgun)
- **Interactive Targets**: Destructible target dummies with health bars, hit-stop effects, spark bursts, and automatic respawning.

## How to Build & Run

### Prerequisites
- Odin compiler (`odin`)
- X11 / OpenGL graphics environment

### Compilation
To build the binary executable:
```bash
odin build . -out:gun_sim
```

### Execution
Run the compiled binary:
```bash
./gun_sim
```

## Controls
- **Mouse Movement**: Aim gun 360 degrees
- **Left Mouse Click / Hold**: Fire gun (semi-auto or full-auto depending on weapon)
- **Spacebar**: Alternative fire key
- **1, 2, 3, 4**: Switch between Glock, AK-47, MP5A3, and Revolver
- **R**: Clear spent bullet casings from the ground
- **ESC**: Exit simulation
