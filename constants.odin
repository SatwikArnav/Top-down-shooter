package main

import "core:math"

// =============================================
// WINDOW & DISPLAY
// =============================================
SCREEN_WIDTH :: 1280
SCREEN_HEIGHT :: 720
RAD2DEG :: f32(180.0 / math.PI)
ENTITY_SCALE :: f32(0.4)
BULLET_DRAW_SCALE :: 2.2 * ENTITY_SCALE
CAMERA_ZOOM :: f32(7)

// =============================================
// POOL SIZES
// =============================================
MAX_CASINGS :: 250
MAX_BULLETS :: 100
MAX_PARTICLES :: 500
MAX_BLOOD :: 200
MAX_SKID_MARKS :: 80
MAX_NPCS :: 15
MAX_GRENADES :: 8
MAX_EXPLOSION_FLASHES :: 8

// =============================================
// PLAYER
// =============================================
PLAYER_SPEED :: f32(90.0)
PLAYER_COLLIDER_R :: f32(6.0) * ENTITY_SCALE

// =============================================
// CAR
// =============================================
CAR_SPEED :: f32(220.0)
CAR_DRAW_SCALE :: f32(4.2)
CAR_COLLIDER_R :: f32(14.0) * ENTITY_SCALE * CAR_DRAW_SCALE
CAR_ENTER_RADIUS :: f32(28.0) * ENTITY_SCALE * CAR_DRAW_SCALE
CAR_EXIT_OFFSET :: f32(22.0) * ENTITY_SCALE * CAR_DRAW_SCALE
CAR_DRIFT_DURATION :: f32(2.5)

// =============================================
// NPC AI
// =============================================
NPC_WALK_SPEED :: f32(25.0)
NPC_FLEE_SPEED :: f32(70.0)
NPC_FLEE_TRIGGER :: f32(280.0)
NPC_SAFE_DIST :: f32(300.0)
NPC_CALM_TIME :: f32(2.0)
NPC_W :: f32(51.2)
NPC_H :: f32(102.4)
NPC_COLLIDER_R :: f32(22.0) * ENTITY_SCALE
NPC_GATHER_DIST :: f32(55.0)
BULLET_FEAR_DIST :: f32(120.0)

// =============================================
// PHYSICS
// =============================================
GRAVITY_Z :: f32(980.0)

// =============================================
// GRENADE
// =============================================
GRENADE_MAX_RANGE :: f32(140.0)
GRENADE_MIN_RANGE :: f32(35.0)
GRENADE_FLIGHT_TIME :: f32(0.85)
GRENADE_BLAST_RADIUS :: f32(90.0)
GRENADE_COOLDOWN :: f32(1.2)
GRENADE_PREVIEW_STEPS :: 28

// =============================================
// UTILITY FUNCTIONS
// =============================================

// Scale a value by the global ENTITY_SCALE.
sc :: proc(v: f32) -> f32 {return v * ENTITY_SCALE}

// Scale a font size by ENTITY_SCALE (rounded).
font_sc :: proc(size: i32) -> i32 {return i32(f32(size) * ENTITY_SCALE + 0.5)}
