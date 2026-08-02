package main

import rl "vendor:raylib"

// Main entry point — sets up the window, loads assets, and runs the game loop.
// All game logic lives in the other .odin files; read CODEBASE_GUIDE.md to navigate them.

main :: proc() {
	rl.SetConfigFlags({.MSAA_4X_HINT, .VSYNC_HINT})
	rl.InitWindow(SCREEN_WIDTH, SCREEN_HEIGHT, "Odin Raylib - Gun & Bullet Simulation Sandbox")
	defer rl.CloseWindow()
	rl.SetTargetFPS(60)

	load_guns()
	defer for i in 0 ..< 4 {rl.UnloadTexture(guns[i].tex_shoot)}

	game_map := load_map("road.tmj")
	defer unload_map(&game_map)
	generate_objectgroup_colliders(&game_map, "obstacles", 0, 0, 1.0)

	npc_tex := load_npc_textures()
	defer unload_npc_textures(npc_tex)

	init_npcs(&game_map, npc_tex)
	init_player(&game_map)
	player_spawn := player.pos
	init_car(&game_map, player_spawn)
	defer unload_car_textures()
	init_targets()

	anim := GunAnimState{}

	for !rl.WindowShouldClose() {
		dt := rl.GetFrameTime()
		map_width := f32(game_map.width * game_map.tilewidth)
		map_height := f32(game_map.height * game_map.tileheight)

		gunshot_fired_this_frame = false

		handle_weapon_switch(&anim)
		handle_reset_key(&game_map)

		move, move_len := read_movement_input()
		handle_car_enter_exit(&game_map)

		if car.occupied {
			update_car_driving(&game_map, move, move_len, dt)
		} else {
			update_player_movement(&game_map, move, move_len, dt)
		}
		update_drift_effects(move_len, dt)

		camera := compute_camera(&game_map)
		aim := compute_aim(camera)
		current_gun := guns[current_gun_idx]

		handle_shooting(current_gun, aim, &anim, dt)
		handle_grenade_input(aim, dt)
		update_recoil(dt)
		update_gun_animation(current_gun, &anim, dt)
		update_casings(dt)
		update_npcs(&game_map, dt)
		resolve_entity_collisions()
		clamp_npcs_to_map(map_width, map_height)
		update_bullets(&game_map, dt)
		update_grenades(dt)
		update_targets(dt)
		update_explosion_flashes(dt)
		update_particles(dt)

		// --- Render ---
		rl.BeginDrawing()
		rl.ClearBackground(rl.Color{18, 24, 38, 255})

		rl.BeginMode2D(camera)
		draw_map(&game_map, 0, 0, 1.0)
		draw_blood_spots()
		draw_skid_marks()
		draw_entity_shadows()
		//draw_targets()
		draw_npcs()
		draw_car()
		draw_casings()
		draw_grenades()
		draw_bullets()
		draw_explosion_flashes()
		draw_particles()

		if !car.occupied {
			draw_grenade_preview(aim)
			draw_player_and_gun(current_gun, aim, anim)
		}
		rl.EndMode2D()

		if !car.occupied {
			draw_crosshair()
		}
		// draw_hud(current_gun)
		rl.EndDrawing()
	}
}

