package main

import "core:math"
import rl "vendor:raylib"

// =============================================
// CAMERA & AIM
// =============================================

compute_camera :: proc(game_map: ^TiledMap) -> rl.Camera2D {
	map_width := f32(game_map.width * game_map.tilewidth)
	map_height := f32(game_map.height * game_map.tileheight)

	cam_target := car.occupied ? car.pos : player.pos
	camera := rl.Camera2D {
		offset   = {f32(SCREEN_WIDTH) / 2, f32(SCREEN_HEIGHT) / 2},
		target   = cam_target,
		rotation = 0,
		zoom     = CAMERA_ZOOM,
	}

	half_view_w := f32(SCREEN_WIDTH) / 2 / CAMERA_ZOOM
	half_view_h := f32(SCREEN_HEIGHT) / 2 / CAMERA_ZOOM
	camera.target.x = math.clamp(camera.target.x, half_view_w, map_width - half_view_w)
	camera.target.y = math.clamp(camera.target.y, half_view_h, map_height - half_view_h)
	return camera
}

compute_aim :: proc(camera: rl.Camera2D) -> AimState {
	gun_origin := player.pos
	mouse_pos := rl.GetMousePosition()
	world_mouse := rl.GetScreenToWorld2D(mouse_pos, camera)
	aim_vector := rl.Vector2{world_mouse.x - gun_origin.x, world_mouse.y - gun_origin.y}
	aim_angle := math.atan2(aim_vector.y, aim_vector.x)

	return AimState {
		gun_origin  = gun_origin,
		world_mouse = world_mouse,
		aim_angle   = aim_angle,
		is_flipped  = math.cos(aim_angle) < 0,
	}
}
