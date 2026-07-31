package main

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// =============================================
// BULLET & CASING SPAWNING
// =============================================

spawn_bullet :: proc(gun: Gun, gun_pos: rl.Vector2, angle: f32, is_flipped: bool) {
	muzzle_off := gun.muzzle_offset
	if is_flipped {
		muzzle_off.y = -muzzle_off.y
	}

	cos_a := math.cos(angle)
	sin_a := math.sin(angle)

	muzzle_pos := rl.Vector2 {
		gun_pos.x + (muzzle_off.x * cos_a - muzzle_off.y * sin_a),
		gun_pos.y + (muzzle_off.x * sin_a + muzzle_off.y * cos_a),
	}

	vel := rl.Vector2{cos_a * gun.bullet_speed, sin_a * gun.bullet_speed}

	new_bullet := Bullet {
		pos     = muzzle_pos,
		vel     = vel,
		angle   = angle * RAD2DEG,
		damage  = gun.damage,
		active  = true,
		texture = gun.tex_bullet,
	}

	for i in 0 ..< MAX_BULLETS {
		if !bullets[i].active {
			bullets[i] = new_bullet
			return
		}
	}
}

spawn_casing :: proc(gun: Gun, gun_pos: rl.Vector2, angle: f32, is_flipped: bool) {
	ch_off := gun.chamber_offset
	if is_flipped {
		ch_off.y = -ch_off.y
	}

	cos_a := math.cos(angle)
	sin_a := math.sin(angle)

	world_ch_pos := rl.Vector2 {
		gun_pos.x + (ch_off.x * cos_a - ch_off.y * sin_a),
		gun_pos.y + (ch_off.x * sin_a + ch_off.y * cos_a),
	}

	eject_dir := rl.Vector2{-cos_a, -sin_a}
	up_dir := rl.Vector2{sin_a, -cos_a}

	eject_speed := rand.float32_range(120, 220)
	up_speed := rand.float32_range(180, 320)

	if is_flipped {
		up_speed = -up_speed
	}

	vel := rl.Vector2 {
		eject_dir.x * eject_speed + up_dir.x * up_speed * 0.3 + rand.float32_range(-30, 30),
		eject_dir.y * eject_speed + up_dir.y * up_speed * 0.3 + rand.float32_range(-30, 30),
	}

	new_casing := Casing {
		pos        = world_ch_pos,
		vel        = vel,
		z          = 0,
		z_vel      = rand.float32_range(200, 400),
		rot        = angle * RAD2DEG + rand.float32_range(-30, 30),
		rot_vel    = rand.float32_range(-720, 720),
		grounded   = false,
		bounce_cnt = 0,
		texture    = gun.tex_casing,
		scale      = gun.casing_scale,
		alpha      = 1.0,
	}

	if casing_count < MAX_CASINGS {
		casings[casing_count] = new_casing
		casing_count += 1
	} else {
		for i in 0 ..< MAX_CASINGS - 1 {
			casings[i] = casings[i + 1]
		}
		casings[MAX_CASINGS - 1] = new_casing
	}
}
