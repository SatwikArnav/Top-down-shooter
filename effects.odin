package main

import "core:math"
import rl "vendor:raylib"

// =============================================
// PARTICLES, BLOOD & SKID MARKS
// =============================================

update_particles :: proc(dt: f32) {
	for i in 0 ..< MAX_PARTICLES {
		p := &particles[i]
		if !p.active {
			continue
		}

		p.life -= dt
		if p.life <= 0 {
			p.active = false
			continue
		}

		p.pos.x += p.vel.x * dt
		p.pos.y += p.vel.y * dt

		if p.is_blood {
			p.z_vel += 1100.0 * dt
			p.z += p.z_vel * dt
			if p.z <= 0 {
				p.active = false
				spawn_blood_spot(rl.Vector2{p.pos.x, p.pos.y})
			}
		} else if p.is_smoke {
			p.z += p.z_vel * dt
			p.z_vel *= 0.95
			p.vel.x *= 0.95
			p.vel.y *= 0.95
		} else {
			p.z_vel += 200.0 * dt
			p.z += p.z_vel * dt
			if p.z < 0 {p.z = 0}
		}
	}
}

draw_blood_spots :: proc() {
	for i in 0 ..< blood_spot_count {
		spot := blood_spots[i]
		rl.DrawEllipse(i32(spot.pos.x), i32(spot.pos.y), spot.rad_x, spot.rad_y, spot.color)
	}
}

draw_skid_marks :: proc() {
	for i in 0 ..< MAX_SKID_MARKS {
		sm := skid_marks[i]
		if !sm.active {continue}
		alpha := sm.life / sm.max_life
		col := rl.Color{30, 30, 30, u8(alpha * 140)}
		rl.DrawEllipse(i32(sm.pos.x), i32(sm.pos.y), sm.rad_x, sm.rad_y, col)
	}
}

draw_particles :: proc() {
	for i in 0 ..< MAX_PARTICLES {
		p := particles[i]
		if !p.active {
			continue
		}
		alpha := p.life / p.max_life
		col := p.color
		col.a = u8(alpha * f32(p.color.a))
		draw_pos := rl.Vector2{p.pos.x, p.pos.y - p.z}

		if p.is_smoke {
			expanded_size := p.size * (1.0 + (1.0 - alpha) * 1.8)
			rl.DrawCircleV(draw_pos, expanded_size, col)
		} else if p.is_blood {
			rl.DrawCircleV(draw_pos, p.size, col)
		} else {
			rl.DrawCircleV(draw_pos, p.size * alpha, col)
		}
	}
}

draw_entity_shadows :: proc() {
	if !car.occupied {
		draw_player_shadow()
	}
	draw_car_shadow()
	draw_target_shadows()
}

update_explosion_flashes :: proc(dt: f32) {
	for i in 0 ..< MAX_EXPLOSION_FLASHES {
		flash := &explosion_flashes[i]
		if !flash.active {
			continue
		}
		flash.life -= dt
		if flash.life <= 0 {
			flash.active = false
		}
	}
}

draw_explosion_flashes :: proc() {
	for i in 0 ..< MAX_EXPLOSION_FLASHES {
		flash := explosion_flashes[i]
		if !flash.active {
			continue
		}

		t := flash.life / flash.max_life
		progress := 1.0 - t
		radius := GRENADE_BLAST_RADIUS * (0.35 + progress * 0.85)

		// Layered golden glow: hot core → gold → orange fringe.
		rl.DrawCircleV(flash.pos, radius * 0.3, rl.Color{255, 250, 200, u8(t * 160)})
		rl.DrawCircleV(flash.pos, radius * 0.55, rl.Color{255, 220, 60, u8(t * 110)})
		rl.DrawCircleV(flash.pos, radius * 0.8, rl.Color{255, 160, 20, u8(t * 70)})
		rl.DrawCircleV(flash.pos, radius, rl.Color{255, 90, 5, u8(t * 35)})
	}
}
