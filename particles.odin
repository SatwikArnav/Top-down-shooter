package main

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// =============================================
// PARTICLE & EFFECT SPAWNING
// =============================================

spawn_particle :: proc(
	pos, vel: rl.Vector2,
	color: rl.Color,
	size, life: f32,
	is_smoke: bool = false,
	is_blood: bool = false,
	z_vel: f32 = 0.0,
) {
	for i in 0 ..< MAX_PARTICLES {
		if !particles[i].active {
			particles[i] = Particle {
				pos      = pos,
				vel      = vel,
				z        = 0,
				z_vel    = z_vel,
				color    = color,
				size     = size,
				life     = life,
				max_life = life,
				active   = true,
				is_smoke = is_smoke,
				is_blood = is_blood,
			}
			return
		}
	}
}

spawn_spark_burst :: proc(pos: rl.Vector2, count: i32) {
	for _ in 0 ..< count {
		angle := rand.float32_range(0, math.TAU)
		speed := rand.float32_range(80, 350)
		vel := rl.Vector2{math.cos(angle) * speed, math.sin(angle) * speed}
		color := rl.GOLD
		if rand.float32() > 0.5 {
			color = rl.ORANGE
		}
		if rand.float32() > 0.85 {
			color = rl.WHITE
		}
		size := rand.float32_range(sc(1.5), sc(3.5))
		life := rand.float32_range(0.1, 0.3)
		spawn_particle(pos, vel, color, size, life, false, false)
	}
}

spawn_muzzle_smoke :: proc(pos: rl.Vector2, count: i32) {
	for _ in 0 ..< count {
		angle := rand.float32_range(0, math.TAU)
		speed := rand.float32_range(15, 75)
		vel := rl.Vector2 {
			math.cos(angle) * speed,
			math.sin(angle) * speed - rand.float32_range(15, 35),
		}
		shade := u8(rand.int32_range(180, 230))
		color := rl.Color{shade, shade, shade, 150}
		size := rand.float32_range(sc(3.0), sc(7.0))
		life := rand.float32_range(0.25, 0.55)
		spawn_particle(pos, vel, color, size, life, true, false)
	}
}

spawn_drift_smoke :: proc(pos: rl.Vector2) {
	for _ in 0 ..< 2 {
		angle := rand.float32_range(0, math.TAU)
		speed := rand.float32_range(10, 40)
		vel := rl.Vector2 {
			math.cos(angle) * speed,
			math.sin(angle) * speed - rand.float32_range(5, 20),
		}
		shade := u8(rand.int32_range(90, 140))
		color := rl.Color{shade, shade, shade, 160}
		size := rand.float32_range(sc(3.0), sc(7.0))
		life := rand.float32_range(0.35, 0.7)
		spawn_particle(pos, vel, color, size, life, true, false)
	}
}

spawn_blood_burst :: proc(pos, bullet_vel: rl.Vector2, combo: i32) {
	count := 12 + combo * 6
	if count > 45 {
		count = 45
	}

	bullet_angle := math.atan2(bullet_vel.y, bullet_vel.x)

	for _ in 0 ..< count {
		spread := rand.float32_range(-0.7, 0.7)
		angle := bullet_angle + spread
		speed := rand.float32_range(100, 280 + f32(combo) * 35)

		vel := rl.Vector2 {
			math.cos(angle) * speed + rand.float32_range(30, 90),
			math.sin(angle) * speed - rand.float32_range(40, 160),
		}

		red_val := u8(rand.int32_range(150, 220))
		color := rl.Color{red_val, 10, 20, 240}
		size := rand.float32_range(sc(2.5), sc(5.5))
		life := rand.float32_range(0.3, 0.8)
		blood_z_vel := rand.float32_range(150, 350)

		spawn_particle(pos, vel, color, size, life, false, true, blood_z_vel)
	}
}

spawn_blood_spot :: proc(pos: rl.Vector2) {
	spot := BloodSpot {
		pos   = pos,
		rad_x = rand.float32_range(sc(4.0), sc(12.0)),
		rad_y = rand.float32_range(sc(2.0), sc(5.0)),
		color = rl.Color{u8(rand.int32_range(120, 180)), 8, 15, u8(rand.int32_range(180, 230))},
	}

	if blood_spot_count < MAX_BLOOD {
		blood_spots[blood_spot_count] = spot
		blood_spot_count += 1
	} else {
		for i in 0 ..< MAX_BLOOD - 1 {
			blood_spots[i] = blood_spots[i + 1]
		}
		blood_spots[MAX_BLOOD - 1] = spot
	}
}

spawn_skid_mark :: proc(pos: rl.Vector2) {
	for i in 0 ..< MAX_SKID_MARKS {
		if !skid_marks[i].active {
			skid_marks[i] = Skid_Mark {
				pos      = pos,
				rad_x    = rand.float32_range(sc(2.5), sc(5.0)),
				rad_y    = rand.float32_range(sc(1.2), sc(2.5)),
				life     = CAR_DRIFT_DURATION,
				max_life = CAR_DRIFT_DURATION,
				active   = true,
			}
			return
		}
	}
}
