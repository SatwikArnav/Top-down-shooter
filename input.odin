package main

import "core:math"
import rl "vendor:raylib"

// =============================================
// INPUT HANDLING
// =============================================

read_movement_input :: proc() -> (move: rl.Vector2, move_len: f32) {
	move = {0, 0}
	if rl.IsKeyDown(.W) || rl.IsKeyDown(.UP) {move.y -= 1}
	if rl.IsKeyDown(.S) || rl.IsKeyDown(.DOWN) {move.y += 1}
	if rl.IsKeyDown(.A) || rl.IsKeyDown(.LEFT) {move.x -= 1}
	if rl.IsKeyDown(.D) || rl.IsKeyDown(.RIGHT) {move.x += 1}

	move_len = math.sqrt(move.x * move.x + move.y * move.y)
	if move_len > 0 {
		move.x /= move_len
		move.y /= move_len
	}
	return
}

handle_weapon_switch :: proc(anim: ^GunAnimState) {
	if rl.IsKeyPressed(.ONE) {
		current_gun_idx = 0
		anim.current_frame = 0
		anim.is_animating = false
	}
	if rl.IsKeyPressed(.TWO) {
		current_gun_idx = 1
		anim.current_frame = 0
		anim.is_animating = false
	}
	if rl.IsKeyPressed(.THREE) {
		current_gun_idx = 2
		anim.current_frame = 0
		anim.is_animating = false
	}
	if rl.IsKeyPressed(.FOUR) {
		current_gun_idx = 3
		anim.current_frame = 0
		anim.is_animating = false
	}
}

handle_reset_key :: proc(game_map: ^TiledMap) {
	if rl.IsKeyPressed(.R) {
		reset_game(game_map)
	}
}
