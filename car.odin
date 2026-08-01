package main

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// =============================================
// CAR: ENTER/EXIT, DRIVING, DRIFT, RENDER
// =============================================

is_near_car :: proc() -> bool {
	dx := player.pos.x - car.pos.x
	dy := player.pos.y - car.pos.y
	return !car.occupied && math.sqrt(dx * dx + dy * dy) <= CAR_ENTER_RADIUS
}

handle_car_enter_exit :: proc(game_map: ^TiledMap) {
	if !rl.IsKeyPressed(.E) {
		return
	}

	if car.occupied {
		fwd := car_dir_forward(car.dir)
		exit_candidates := [4]rl.Vector2 {
			{car.pos.x + fwd.x * CAR_EXIT_OFFSET, car.pos.y + fwd.y * CAR_EXIT_OFFSET},
			{car.pos.x - fwd.y * CAR_EXIT_OFFSET, car.pos.y + fwd.x * CAR_EXIT_OFFSET},
			{car.pos.x + fwd.y * CAR_EXIT_OFFSET, car.pos.y - fwd.x * CAR_EXIT_OFFSET},
			{car.pos.x - fwd.x * CAR_EXIT_OFFSET, car.pos.y - fwd.y * CAR_EXIT_OFFSET},
		}
		placed := false
		for cand in exit_candidates {
			if !is_in_map_collider(game_map, cand, PLAYER_COLLIDER_R) {
				player.pos = cand
				placed = true
				break
			}
		}
		if !placed {
			player.pos = exit_candidates[0]
		}
		player.vel = {0, 0}
		car.occupied = false
		car.vel = {0, 0}
	} else if is_near_car() {
		car.occupied = true
		player.vel = {0, 0}
		player.walk_timer = 0
	}
}

update_car_driving :: proc(game_map: ^TiledMap, move: rl.Vector2, move_len, dt: f32) {
	map_width := f32(game_map.width * game_map.tilewidth)
	map_height := f32(game_map.height * game_map.tileheight)

	car.prev_dir = car.dir
	car.vel.x = move.x * car.speed
	car.vel.y = move.y * car.speed

	next_cx := car.pos.x + car.vel.x * dt
	if !is_in_map_collider(game_map, {next_cx, car.pos.y}, car.collider_r) {
		car.pos.x = next_cx
	}
	next_cy := car.pos.y + car.vel.y * dt
	if !is_in_map_collider(game_map, {car.pos.x, next_cy}, car.collider_r) {
		car.pos.y = next_cy
	}
	car.pos.x = math.clamp(car.pos.x, 20, map_width - 20)
	car.pos.y = math.clamp(car.pos.y, 20, map_height - 20)

	if move_len > 0 {
		car.dir = get_car_dir_from_velocity(car.vel.x, car.vel.y)
		if car.dir != car.prev_dir {
			car.drift_timer = CAR_DRIFT_DURATION
		}
	}

	player.pos = car.pos
}

update_drift_effects :: proc(move_len, dt: f32) {
	if car.drift_timer > 0 {
		car.drift_timer -= dt
		if car.occupied && move_len > 0 {
			back := car_dir_forward(car.dir)
			smoke_pos := rl.Vector2{car.pos.x - back.x * sc(8), car.pos.y - back.y * sc(8)}
			spawn_drift_smoke(smoke_pos)
			if rand.float32() < 0.35 {
				spawn_skid_mark(smoke_pos)
			}
		}
	}

	for i in 0 ..< MAX_SKID_MARKS {
		if skid_marks[i].active {
			skid_marks[i].life -= dt
			if skid_marks[i].life <= 0 {
				skid_marks[i].active = false
			}
		}
	}
}

draw_car :: proc() {
	tex := car.tex[car.dir]
	tw := f32(tex.width) * ENTITY_SCALE * CAR_DRAW_SCALE
	th := f32(tex.height) * ENTITY_SCALE * CAR_DRAW_SCALE
	bob: f32 = 0
	if car.occupied && (math.abs(car.vel.x) > 1 || math.abs(car.vel.y) > 1) {
		bob = math.sin(f32(rl.GetTime()) * 28.0) * 0.6
	}
	src := rl.Rectangle{0, 0, f32(tex.width), f32(tex.height)}
	dest := rl.Rectangle{car.pos.x, car.pos.y + bob, tw, th}
	origin := rl.Vector2{tw / 2, th / 2}
	rl.DrawTexturePro(tex, src, dest, origin, 0, rl.WHITE)

	if !car.occupied {
		dx := player.pos.x - car.pos.x
		dy := player.pos.y - car.pos.y
		if math.sqrt(dx * dx + dy * dy) <= CAR_ENTER_RADIUS {
			rl.DrawText(
				"Press E to enter",
				i32(car.pos.x - sc(40)),
				i32(car.pos.y - th / 2 - sc(18)),
				font_sc(14),
				rl.Color{255, 230, 120, 255},
			)
		}
	} else {
		rl.DrawText(
			"Press E to exit",
			i32(car.pos.x - sc(36)),
			i32(car.pos.y - th / 2 - sc(18)),
			font_sc(12),
			rl.Color{180, 220, 255, 200},
		)
	}
}

draw_ellipse_rotated :: proc(center: rl.Vector2, rad_h, rad_v, rotation_deg: f32, color: rl.Color) {
	@(static) points: [18]rl.Vector2
	segments :: 16

	points[0] = center
	rot := rotation_deg * (math.PI / 180.0)
	cos_r := math.cos(rot)
	sin_r := math.sin(rot)

	for i in 0 ..< segments {
		t := f32(i) / f32(segments) * (2.0 * math.PI)
		lx := math.cos(t) * rad_h
		ly := math.sin(t) * rad_v
		points[i + 1] = {
			center.x + lx * cos_r - ly * sin_r,
			center.y + lx * sin_r + ly * cos_r,
		}
	}
	points[segments + 1] = points[1]
	rl.DrawTriangleFan(&points[0], segments + 2, color)
}

draw_car_shadow :: proc() {
	fwd := car_dir_forward(car.dir)
	rotation_deg := math.atan2(fwd.y, fwd.x) * RAD2DEG
	center := rl.Vector2{car.pos.x, car.pos.y + sc(4)}
	draw_ellipse_rotated(
		center,
		car.collider_r * 1.1,
		car.collider_r * 0.45,
		rotation_deg,
		rl.Color{0, 0, 0, 90},
	)
}
