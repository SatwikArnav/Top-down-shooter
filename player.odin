package main

import "core:math"
import rl "vendor:raylib"

// =============================================
// PLAYER MOVEMENT & RENDERING
// =============================================

update_player_movement :: proc(game_map: ^TiledMap, move: rl.Vector2, move_len, dt: f32) {
	map_width := f32(game_map.width * game_map.tilewidth)
	map_height := f32(game_map.height * game_map.tileheight)

	player.vel.x = move.x * player.speed
	player.vel.y = move.y * player.speed

	next_pos_x := player.pos.x + player.vel.x * dt
	if !is_in_map_collider(game_map, {next_pos_x, player.pos.y}, PLAYER_COLLIDER_R) {
		player.pos.x = next_pos_x
	}
	next_pos_y := player.pos.y + player.vel.y * dt
	if !is_in_map_collider(game_map, {player.pos.x, next_pos_y}, PLAYER_COLLIDER_R) {
		player.pos.y = next_pos_y
	}
	player.pos.x = math.clamp(player.pos.x, 15, map_width - 15)
	player.pos.y = math.clamp(player.pos.y, 15, map_height - 15)

	if move_len > 0 {
		player.walk_timer += dt * 14.0
	} else {
		player.walk_timer = math.lerp(player.walk_timer, f32(0), dt * 10.0)
	}

	// Solid car body: push player out if overlapping parked car.
	pdx := player.pos.x - car.pos.x
	pdy := player.pos.y - car.pos.y
	pdist := math.sqrt(pdx * pdx + pdy * pdy)
	min_dist := car.collider_r + PLAYER_COLLIDER_R
	if pdist < min_dist && pdist > 0.01 {
		overlap := min_dist - pdist
		player.pos.x += (pdx / pdist) * overlap
		player.pos.y += (pdy / pdist) * overlap
	} else if pdist < min_dist {
		player.pos.x += min_dist
	}
}

draw_player_and_gun :: proc(gun: Gun, aim: AimState, anim: GunAnimState) {
	draw_gun_pos := rl.Vector2{aim.gun_origin.x + recoil_offset.x, aim.gun_origin.y + recoil_offset.y}
	gun_rot_deg := (aim.aim_angle * RAD2DEG) + recoil_rot

	ps := ENTITY_SCALE
	leg_offset_l := math.sin(player.walk_timer) * 7.0 * ps
	leg_offset_r := -leg_offset_l
	shoe_lift_l := math.clamp(-math.cos(player.walk_timer) * 4.0 * ps, 0.0, 4.0 * ps)
	shoe_lift_r := math.clamp(math.cos(player.walk_timer) * 4.0 * ps, 0.0, 4.0 * ps)

	// Legs
	rl.DrawRectangleV(
		{aim.gun_origin.x - 7 * ps, aim.gun_origin.y + 20 * ps + leg_offset_l},
		{6 * ps, 28 * ps},
		rl.Color{40, 50, 70, 255},
	)
	rl.DrawRectangleV(
		{aim.gun_origin.x + 1 * ps, aim.gun_origin.y + 20 * ps + leg_offset_r},
		{6 * ps, 28 * ps},
		rl.Color{40, 50, 70, 255},
	)
	// Shoes
	rl.DrawRectangleV(
		{aim.gun_origin.x - 8 * ps, aim.gun_origin.y + 44 * ps + leg_offset_l - shoe_lift_l},
		{8 * ps, 5 * ps},
		rl.Color{20, 25, 35, 255},
	)
	rl.DrawRectangleV(
		{aim.gun_origin.x, aim.gun_origin.y + 44 * ps + leg_offset_r - shoe_lift_r},
		{8 * ps, 5 * ps},
		rl.Color{20, 25, 35, 255},
	)
	// Hips
	rl.DrawRectangleV(
		{aim.gun_origin.x - 10 * ps, aim.gun_origin.y + 12 * ps},
		{20 * ps, 10 * ps},
		rl.Color{50, 60, 85, 255},
	)
	// Torso
	rl.DrawRectangleV(
		{aim.gun_origin.x - 11 * ps, aim.gun_origin.y - 8 * ps},
		{22 * ps, 22 * ps},
		rl.Color{0, 120, 80, 255},
	)
	rl.DrawRectangleLinesEx(
		{aim.gun_origin.x - 11 * ps, aim.gun_origin.y - 8 * ps, 22 * ps, 22 * ps},
		1,
		rl.Color{0, 80, 60, 255},
	)
	// Collar
	rl.DrawRectangleV(
		{aim.gun_origin.x - 5 * ps, aim.gun_origin.y - 8 * ps},
		{10 * ps, 4 * ps},
		rl.Color{0, 160, 110, 255},
	)
	// Neck & head
	rl.DrawRectangleV(
		{aim.gun_origin.x - 3 * ps, aim.gun_origin.y - 14 * ps},
		{6 * ps, 8 * ps},
		rl.Color{230, 195, 160, 255},
	)
	rl.DrawCircleV({aim.gun_origin.x, aim.gun_origin.y - 22 * ps}, 11 * ps, rl.Color{240, 205, 170, 255})
	rl.DrawCircleLines(
		i32(aim.gun_origin.x),
		i32(aim.gun_origin.y - 22 * ps),
		11 * ps,
		rl.Color{180, 150, 120, 255},
	)
	// Hair
	rl.DrawCircleV({aim.gun_origin.x, aim.gun_origin.y - 26 * ps}, 9 * ps, rl.Color{50, 35, 25, 255})
	rl.DrawCircleLines(
		i32(aim.gun_origin.x),
		i32(aim.gun_origin.y - 26 * ps),
		9 * ps,
		rl.Color{25, 18, 12, 255},
	)

	src_h := gun.frame_h
	if aim.is_flipped {
		src_h = -src_h
	}
	src_rec := rl.Rectangle {
		f32(anim.current_frame) * gun.frame_w,
		0,
		gun.frame_w,
		src_h,
	}
	gun_scale := ENTITY_SCALE
	dest_rec := rl.Rectangle {
		draw_gun_pos.x,
		draw_gun_pos.y,
		gun.frame_w * gun_scale,
		gun.frame_h * gun_scale,
	}
	pivot_origin := rl.Vector2{dest_rec.width * 0.2, dest_rec.height * 0.5}

	rl.DrawTexturePro(gun.tex_shoot, src_rec, dest_rec, pivot_origin, gun_rot_deg, rl.WHITE)

	// Hands on the grip
	gun_rad := gun_rot_deg * (math.PI / 180.0)
	cos_g := math.cos(gun_rad)
	sin_g := math.sin(gun_rad)
	palm_r := math.max(f32(1.5), dest_rec.height * 0.12)
	y_nudge := dest_rec.height * 0.04
	palm_col := rl.Color{210, 180, 140, 255}
	palm_outline := rl.Color{120, 90, 50, 255}

	palm_rear := local_to_world(
		draw_gun_pos,
		pivot_origin,
		{pivot_origin.x + dest_rec.width * 0.02, pivot_origin.y + y_nudge},
		cos_g,
		sin_g,
	)
	palm_front := local_to_world(
		draw_gun_pos,
		pivot_origin,
		{pivot_origin.x + dest_rec.width * 0.22, pivot_origin.y - y_nudge},
		cos_g,
		sin_g,
	)
	rl.DrawCircleV(palm_rear, palm_r, palm_col)
	rl.DrawCircleLines(i32(palm_rear.x), i32(palm_rear.y), palm_r, palm_outline)
	rl.DrawCircleV(palm_front, palm_r, palm_col)
	rl.DrawCircleLines(i32(palm_front.x), i32(palm_front.y), palm_r, palm_outline)

	rl.DrawLineV(aim.gun_origin, aim.world_mouse, rl.Color{0, 200, 140, 40})
}

// Rotate a local gun-space point into world space.
local_to_world :: proc(dest, pivot, local: rl.Vector2, c, s: f32) -> rl.Vector2 {
	ox := local.x - pivot.x
	oy := local.y - pivot.y
	return {dest.x + c * ox - s * oy, dest.y + s * ox + c * oy}
}

draw_player_shadow :: proc() {
	ps := ENTITY_SCALE
	// gun_origin is at the torso; shoes end ~49*ps below that.
	feet_y := player.pos.y + 49 * ps
	rl.DrawEllipse(
		i32(player.pos.x),
		i32(feet_y),
		10 * ps,
		sc(6),
		rl.Color{0, 0, 0, 90},
	)
}

draw_crosshair :: proc() {
	mouse_pos := rl.GetMousePosition()
	rl.DrawCircleLines(i32(mouse_pos.x), i32(mouse_pos.y), 10, rl.Color{0, 255, 180, 200})
	rl.DrawCircleV(mouse_pos, 2, rl.RED)
}
