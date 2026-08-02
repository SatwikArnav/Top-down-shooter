package main

import rl "vendor:raylib"

// =============================================
// GLOBAL STATE — mutable pools and singletons
// =============================================

// Entity pools
casings: [MAX_CASINGS]Casing
casing_count: int = 0

bullets: [MAX_BULLETS]Bullet
bullet_count: int = 0

grenades: [MAX_GRENADES]Grenade
grenade_cooldown: f32 = 0.0
grenade_charging: bool = false

particles: [MAX_PARTICLES]Particle

blood_spots: [MAX_BLOOD]BloodSpot
blood_spot_count: int = 0

skid_marks: [MAX_SKID_MARKS]Skid_Mark

explosion_flashes: [MAX_EXPLOSION_FLASHES]ExplosionFlash

// Weapons
guns: [4]Gun
current_gun_idx: i32 = 0

// World entities
targets: [2]Target
npcs: [MAX_NPCS]NPC
player: Player
car: Car

// Stats & counters
total_shots: i32 = 0
recoil_offset: rl.Vector2 = {0, 0}
recoil_rot: f32 = 0.0

// Gunshot event (per-frame flag for NPC AI)
gunshot_fired_this_frame: bool = false
gunshot_origin: rl.Vector2 = {0, 0}
