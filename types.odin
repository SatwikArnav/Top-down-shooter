package main

import rl "vendor:raylib"

// =============================================
// ENUMS
// =============================================

Facing :: enum {
	Up,
	Down,
	Left,
	Right,
}

Car_Dir :: enum {
	N,
	NE,
	E,
	SE,
	S,
	SW,
	W,
	NW,
}

NPC_State :: enum {
	Idle,
	Walking,
	Gathering,
	Fleeing,
}

// =============================================
// ENTITY STRUCTS
// =============================================

Player :: struct {
	pos:        rl.Vector2,
	vel:        rl.Vector2,
	speed:      f32,
	walk_timer: f32,
}

Car :: struct {
	pos:         rl.Vector2,
	vel:         rl.Vector2,
	dir:         Car_Dir,
	occupied:    bool,
	speed:       f32,
	collider_r:  f32,
	tex:         [8]rl.Texture2D,
	drift_timer: f32,
	prev_dir:    Car_Dir,
}

NPC :: struct {
	pos:            rl.Vector2,
	vel:            rl.Vector2,
	width:          f32,
	height:         f32,
	hp:             f32,
	max_hp:         f32,
	hit_combo:      i32,
	combo_timer:    f32,
	hit_timer:      f32,
	tilt_angle:     f32,
	tex_idle:       [4]rl.Texture2D,
	tex_walk:       [4]rl.Texture2D,
	facing:         Facing,
	anim_frame:     i32,
	anim_timer:     f32,
	respawn_t:      f32,
	destroyed:      bool,
	state:          NPC_State,
	state_timer:    f32,
	calm_timer:     f32,
	gather_partner: i32,
}

Target :: struct {
	pos:       rl.Vector2,
	width:     f32,
	height:    f32,
	hp:        f32,
	max_hp:    f32,
	hit_timer: f32,
	shake:     f32,
	destroyed: bool,
	respawn_t: f32,
}

// =============================================
// WEAPON & PROJECTILE STRUCTS
// =============================================

Gun :: struct {
	name:           string,
	tex_shoot:      rl.Texture2D,
	tex_casing:     rl.Texture2D,
	tex_bullet:     rl.Texture2D,
	frame_w:        f32,
	frame_h:        f32,
	total_frames:   i32,
	fire_rate:      f32,
	bullet_speed:   f32,
	recoil_force:   f32,
	damage:         f32,
	casing_scale:   f32,
	muzzle_offset:  rl.Vector2,
	chamber_offset: rl.Vector2,
	auto_fire:      bool,
}

Bullet :: struct {
	pos:     rl.Vector2,
	vel:     rl.Vector2,
	angle:   f32,
	damage:  f32,
	active:  bool,
	texture: rl.Texture2D,
}

Grenade :: struct {
	pos:    rl.Vector2,
	vel:    rl.Vector2,
	z:      f32,
	z_vel:  f32,
	active: bool,
}

Casing :: struct {
	pos:        rl.Vector2,
	vel:        rl.Vector2,
	z:          f32,
	z_vel:      f32,
	rot:        f32,
	rot_vel:    f32,
	grounded:   bool,
	bounce_cnt: i32,
	texture:    rl.Texture2D,
	scale:      f32,
	alpha:      f32,
}

// =============================================
// PARTICLE / EFFECT STRUCTS
// =============================================

Particle :: struct {
	pos:      rl.Vector2,
	vel:      rl.Vector2,
	z:        f32,
	z_vel:    f32,
	color:    rl.Color,
	size:     f32,
	life:     f32,
	max_life: f32,
	active:   bool,
	is_smoke: bool,
	is_blood: bool,
}

BloodSpot :: struct {
	pos:   rl.Vector2,
	rad_x: f32,
	rad_y: f32,
	color: rl.Color,
}

Skid_Mark :: struct {
	pos:      rl.Vector2,
	rad_x:    f32,
	rad_y:    f32,
	life:     f32,
	max_life: f32,
	active:   bool,
}

ExplosionFlash :: struct {
	pos:      rl.Vector2,
	life:     f32,
	max_life: f32,
	active:   bool,
}

// =============================================
// RUNTIME STATE (per-frame / loop locals)
// =============================================

// Tracks gun fire cooldown and shoot-sprite animation frame.
GunAnimState :: struct {
	shoot_cooldown: f32,
	anim_timer:     f32,
	current_frame:  i32,
	is_animating:   bool,
}

// Mouse aim converted to world space for the current camera.
AimState :: struct {
	gun_origin:  rl.Vector2,
	world_mouse: rl.Vector2,
	aim_angle:   f32,
	is_flipped:  bool,
}

// Shared NPC sprite sheets loaded once at startup.
NpcTextures :: struct {
	idle: [4]rl.Texture2D,
	walk: [4]rl.Texture2D,
}
