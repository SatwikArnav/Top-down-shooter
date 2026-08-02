package main

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// =============================================
// GRENADE — mouse-aimed throw, arc physics, blast
// =============================================

compute_grenade_landing :: proc(origin, world_mouse: rl.Vector2) -> rl.Vector2 {
	delta := rl.Vector2{world_mouse.x - origin.x, world_mouse.y - origin.y}
	dist := math.sqrt(delta.x * delta.x + delta.y * delta.y)

	if dist < 0.001 {
		return {origin.x + GRENADE_MIN_RANGE, origin.y}
	}

	clamped := dist
	if clamped < GRENADE_MIN_RANGE {
		clamped = GRENADE_MIN_RANGE
	}
	if clamped > GRENADE_MAX_RANGE {
		clamped = GRENADE_MAX_RANGE
	}

	scale := clamped / dist
	return {origin.x + delta.x * scale, origin.y + delta.y * scale}
}

compute_grenade_trajectory :: proc(start, landing: rl.Vector2) -> (vel: rl.Vector2, z_vel: f32) {
	vel = rl.Vector2 {
		(landing.x - start.x) / GRENADE_FLIGHT_TIME,
		(landing.y - start.y) / GRENADE_FLIGHT_TIME,
	}
	z_vel = 0.5 * GRAVITY_Z * GRENADE_FLIGHT_TIME
	return
}

grenade_arc_point :: proc(start: rl.Vector2, vel: rl.Vector2, z_vel, t: f32) -> rl.Vector2 {
	z := z_vel*t - 0.5*GRAVITY_Z*t*t
	return {start.x + vel.x*t, start.y + vel.y*t - z}
}

handle_grenade_input :: proc(aim: AimState, dt: f32) {
	if grenade_cooldown > 0 {
		grenade_cooldown -= dt
	}

	if car.occupied {
		grenade_charging = false
		return
	}

	grenade_charging = rl.IsKeyDown(.G)

	if rl.IsKeyReleased(.G) && grenade_cooldown <= 0 {
		throw_grenade(aim)
		grenade_cooldown = GRENADE_COOLDOWN
	}
}

throw_grenade :: proc(aim: AimState) {
	landing := compute_grenade_landing(aim.gun_origin, aim.world_mouse)
	vel, z_vel := compute_grenade_trajectory(aim.gun_origin, landing)

	for i in 0 ..< MAX_GRENADES {
		if grenades[i].active {
			continue
		}
		grenades[i] = Grenade {
			pos    = aim.gun_origin,
			vel    = vel,
			z      = 0,
			z_vel  = z_vel,
			active = true,
		}
		return
	}
}

update_grenades :: proc(dt: f32) {
	for i in 0 ..< MAX_GRENADES {
		g := &grenades[i]
		if !g.active {
			continue
		}

		g.z_vel -= GRAVITY_Z * dt
		g.z += g.z_vel * dt
		g.pos.x += g.vel.x * dt
		g.pos.y += g.vel.y * dt

		if g.z <= 0 {
			g.z = 0
			explode_grenade(g.pos)
			g.active = false
		}
	}
}

explode_grenade :: proc(pos: rl.Vector2) {
	spawn_explosion_flash(pos)
	spawn_explosion_fire(pos)
	spawn_spark_burst(pos, 28)
	spawn_muzzle_smoke(pos, 10)
	spawn_explosion_smoke(pos)

	for npc_idx in 0 ..< MAX_NPCS {
		npc := &npcs[npc_idx]
		if npc.destroyed {
			continue
		}

		center := rl.Vector2{npc.pos.x + npc.width / 2, npc.pos.y + npc.height / 2}
		dx := center.x - pos.x
		dy := center.y - pos.y
		if dx*dx + dy*dy > GRENADE_BLAST_RADIUS*GRENADE_BLAST_RADIUS {
			continue
		}

		npc.hp = 0
		npc.destroyed = true
		npc.respawn_t = 5.0
		npc.hit_timer = 0.2
		spawn_blood_burst(center, {0, 0}, 10)
	}
}

spawn_explosion_smoke :: proc(pos: rl.Vector2) {
	for _ in 0 ..< 16 {
		angle := rand.float32_range(0, math.TAU)
		speed := rand.float32_range(30, 120)
		vel := rl.Vector2{math.cos(angle) * speed, math.sin(angle) * speed}
		shade := u8(rand.int32_range(60, 120))
		color := rl.Color{shade, shade, shade, 180}
		size := rand.float32_range(sc(5.0), sc(12.0))
		life := rand.float32_range(0.5, 1.2)
		spawn_particle(pos, vel, color, size, life, true, false, rand.float32_range(80, 200))
	}
}

spawn_explosion_fire :: proc(pos: rl.Vector2) {
	for _ in 0 ..< 26 {
		angle := rand.float32_range(0, math.TAU)
		speed := rand.float32_range(50, 200)
		vel := rl.Vector2{math.cos(angle) * speed, math.sin(angle) * speed}

		roll := rand.float32()
		color: rl.Color
		switch {
		case roll > 0.75:
			color = rl.Color{255, 250, 210, 235}
		case roll > 0.45:
			color = rl.Color{255, 215, 45, 230}
		case roll > 0.2:
			color = rl.Color{255, 150, 25, 220}
		case:
			color = rl.Color{255, 80, 10, 200}
		}

		size := rand.float32_range(sc(7.0), sc(16.0))
		life := rand.float32_range(0.35, 0.75)
		spawn_particle(pos, vel, color, size, life, true, false, rand.float32_range(60, 160))
	}
}

spawn_explosion_flash :: proc(pos: rl.Vector2) {
	for i in 0 ..< MAX_EXPLOSION_FLASHES {
		if explosion_flashes[i].active {
			continue
		}
		explosion_flashes[i] = ExplosionFlash {
			pos      = pos,
			life     = 0.5,
			max_life = 0.5,
			active   = true,
		}
		return
	}
}

draw_grenade_preview :: proc(aim: AimState) {
	if !grenade_charging || car.occupied {
		return
	}

	origin := aim.gun_origin
	landing := compute_grenade_landing(origin, aim.world_mouse)
	vel, z_vel := compute_grenade_trajectory(origin, landing)

	// Max throw range ring.
	rl.DrawCircleLines(
		i32(origin.x),
		i32(origin.y),
		GRENADE_MAX_RANGE,
		rl.Color{0, 200, 140, 35},
	)

	// Dashed arc preview.
	prev_pt := grenade_arc_point(origin, vel, z_vel, 0)
	for step in 1 ..= GRENADE_PREVIEW_STEPS {
		t := f32(step) / f32(GRENADE_PREVIEW_STEPS) * GRENADE_FLIGHT_TIME
		pt := grenade_arc_point(origin, vel, z_vel, t)
		if step % 2 == 0 {
			rl.DrawLineEx(prev_pt, pt, sc(1.8), rl.Color{0, 200, 140, 140})
		}
		prev_pt = pt
	}

	// Landing marker + blast radius hint.
	rl.DrawCircleLines(i32(landing.x), i32(landing.y), sc(6), rl.Color{255, 90, 50, 220})
	rl.DrawCircleLines(
		i32(landing.x),
		i32(landing.y),
		GRENADE_BLAST_RADIUS,
		rl.Color{255, 90, 50, 50},
	)
}

draw_grenades :: proc() {
	for i in 0 ..< MAX_GRENADES {
		g := grenades[i]
		if !g.active {
			continue
		}

		// Ground shadow stays at pos; sprite floats above via z.
		rl.DrawEllipse(
			i32(g.pos.x),
			i32(g.pos.y),
			sc(5),
			sc(2),
			rl.Color{0, 0, 0, 70},
		)

		draw_y := g.pos.y - g.z
		body_col := rl.Color{60, 80, 40, 255}
		pin_col := rl.Color{200, 50, 40, 255}
		rl.DrawCircleV({g.pos.x, draw_y}, sc(4.5), body_col)
		rl.DrawCircleV({g.pos.x, draw_y - sc(3)}, sc(1.8), pin_col)
		rl.DrawCircleLines(i32(g.pos.x), i32(draw_y), sc(4.5), rl.Color{30, 40, 20, 255})
	}
}

clear_grenades :: proc() {
	for i in 0 ..< MAX_GRENADES {
		grenades[i].active = false
	}
	for i in 0 ..< MAX_EXPLOSION_FLASHES {
		explosion_flashes[i].active = false
	}
	grenade_cooldown = 0
	grenade_charging = false
}
