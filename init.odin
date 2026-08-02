package main

import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// =============================================
// ASSET LOADING & WORLD SETUP
// =============================================

load_guns :: proc() {
	guns[0] = Gun {
		name           = "Glock P80",
		tex_shoot      = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/02 - Sprite sheets/Glock - P80 [64x48]/[SHOOT WITH CASING AND MUZZLE FLASH] Glock - P80.png",
		),
		tex_casing     = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/01 - Individual sprites/Bullets & Ammo/Glock - P80/Casing & Bullet.png",
		),
		tex_bullet     = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/01 - Individual sprites/Bullets & Ammo/Glock - P80/Bullet.png",
		),
		frame_w        = 64,
		frame_h        = 48,
		total_frames   = 12,
		fire_rate      = 0.16,
		bullet_speed   = 1500,
		recoil_force   = 12,
		damage         = 35.0,
		casing_scale   = 1.8 * ENTITY_SCALE,
		muzzle_offset  = {45 * ENTITY_SCALE, -12 * ENTITY_SCALE},
		chamber_offset = {10 * ENTITY_SCALE, -14 * ENTITY_SCALE},
		auto_fire      = false,
	}

	guns[1] = Gun {
		name           = "AK-47 Assault Rifle",
		tex_shoot      = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/02 - Sprite sheets/AK 47 [96x48]/[SHOOT WITH CASING AND MUZZLE FLASH] AK 47.png",
		),
		tex_casing     = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/01 - Individual sprites/Bullets & Ammo/AK 47/Casing & Bullet.png",
		),
		tex_bullet     = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/01 - Individual sprites/Bullets & Ammo/AK 47/Bullet.png",
		),
		frame_w        = 96,
		frame_h        = 48,
		total_frames   = 12,
		fire_rate      = 0.08,
		bullet_speed   = 1800,
		recoil_force   = 18,
		damage         = 65.0,
		casing_scale   = 2.0 * ENTITY_SCALE,
		muzzle_offset  = {75 * ENTITY_SCALE, -12 * ENTITY_SCALE},
		chamber_offset = {25 * ENTITY_SCALE, -14 * ENTITY_SCALE},
		auto_fire      = true,
	}

	guns[2] = Gun {
		name           = "MP5A3 Submachine Gun",
		tex_shoot      = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/02 - Sprite sheets/Submachine - MP5A3 [80x48]/[SHOOT WITH CASING AND MUZZLE FLASH] Submachine - MP5A3.png",
		),
		tex_casing     = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/01 - Individual sprites/Bullets & Ammo/Submachine - MP5A3/Casing & Bullet.png",
		),
		tex_bullet     = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/01 - Individual sprites/Bullets & Ammo/Submachine - MP5A3/Bullet.png",
		),
		frame_w        = 80,
		frame_h        = 48,
		total_frames   = 12,
		fire_rate      = 0.065,
		bullet_speed   = 1600,
		recoil_force   = 10,
		damage         = 32.0,
		casing_scale   = 1.7 * ENTITY_SCALE,
		muzzle_offset  = {60 * ENTITY_SCALE, -12 * ENTITY_SCALE},
		chamber_offset = {20 * ENTITY_SCALE, -14 * ENTITY_SCALE},
		auto_fire      = true,
	}

	guns[3] = Gun {
		name           = "Revolver Colt .45",
		tex_shoot      = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/02 - Sprite sheets/Revolver - Colt 45 [64x32]/[SHOOT WITH MUZZLE FLASH] Revolver - Colt 45.png",
		),
		tex_casing     = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/01 - Individual sprites/Bullets & Ammo/Revolver - Colt 45/Casing & Bullet.png",
		),
		tex_bullet     = rl.LoadTexture(
			"assets/Guns_V1.01 - Commission - Copy/01 - Individual sprites/Bullets & Ammo/Revolver - Colt 45/Bullet.png",
		),
		frame_w        = 64,
		frame_h        = 32,
		total_frames   = 12,
		fire_rate      = 0.32,
		bullet_speed   = 1400,
		recoil_force   = 24,
		damage         = 85.0,
		casing_scale   = 2.2 * ENTITY_SCALE,
		muzzle_offset  = {48 * ENTITY_SCALE, -8 * ENTITY_SCALE},
		chamber_offset = {12 * ENTITY_SCALE, -10 * ENTITY_SCALE},
		auto_fire      = false,
	}
}

load_npc_textures :: proc() -> NpcTextures {
	return NpcTextures {
		idle = {
			rl.LoadTexture("businessman1/businessman1_idle_up.png"),
			rl.LoadTexture("businessman1/businessman1_idle_down.png"),
			rl.LoadTexture("businessman1/businessman1_idle_left.png"),
			rl.LoadTexture("businessman1/businessman1_idle_right.png"),
		},
		walk = {
			rl.LoadTexture("businessman1/businessman1_walk_up.png"),
			rl.LoadTexture("businessman1/businessman1_walk_down.png"),
			rl.LoadTexture("businessman1/businessman1_walk_left.png"),
			rl.LoadTexture("businessman1/businessman1_walk_right.png"),
		},
	}
}

unload_npc_textures :: proc(tex: NpcTextures) {
	for t in tex.idle {rl.UnloadTexture(t)}
	for t in tex.walk {rl.UnloadTexture(t)}
}

init_npcs :: proc(game_map: ^TiledMap, tex: NpcTextures) {
	map_w := f32(game_map.width * game_map.tilewidth)
	map_h := f32(game_map.height * game_map.tileheight)

	for i in 0 ..< MAX_NPCS {
		spawn_p := get_valid_spawn_pos(game_map, NPC_COLLIDER_R, 50, map_w - 50, 50, map_h - 50)
		npcs[i] = NPC {
			pos            = {
				spawn_p.x - NPC_W * ENTITY_SCALE / 2,
				spawn_p.y - NPC_H * ENTITY_SCALE * 0.7,
			},
			vel            = {0, 0},
			width          = NPC_W * ENTITY_SCALE,
			height         = NPC_H * ENTITY_SCALE,
			hp             = 100,
			max_hp         = 100,
			hit_combo      = 0,
			combo_timer    = 0,
			hit_timer      = 0,
			tilt_angle     = 0,
			tex_idle       = tex.idle,
			tex_walk       = tex.walk,
			facing         = cast(Facing)rand.int32_range(0, 4),
			anim_frame     = 0,
			anim_timer     = 0,
			respawn_t      = 0,
			destroyed      = false,
			state          = .Idle,
			state_timer    = rand.float32_range(1.0, 4.0),
			calm_timer     = 0,
			gather_partner = -1,
		}
	}
}

init_player :: proc(game_map: ^TiledMap) {
	map_w := f32(game_map.width * game_map.tilewidth)
	map_h := f32(game_map.height * game_map.tileheight)
	spawn := get_valid_spawn_pos(game_map, PLAYER_COLLIDER_R, 50, map_w - 50, 50, map_h - 50)
	player = Player {
		pos        = spawn,
		vel        = {0, 0},
		speed      = PLAYER_SPEED,
		walk_timer = 0,
	}
}

init_car :: proc(game_map: ^TiledMap, player_spawn: rl.Vector2) {
	map_w := f32(game_map.width * game_map.tilewidth)
	map_h := f32(game_map.height * game_map.tileheight)

	car_tex := [8]rl.Texture2D {
		rl.LoadTexture("assets/drivable_car/Zombie-Tileset---_0168_Capa-169.png"),
		rl.LoadTexture("assets/drivable_car/Zombie-Tileset---_0169_Capa-170.png"),
		rl.LoadTexture("assets/drivable_car/Zombie-Tileset---_0170_Capa-171.png"),
		rl.LoadTexture("assets/drivable_car/Zombie-Tileset---_0171_Capa-172.png"),
		rl.LoadTexture("assets/drivable_car/Zombie-Tileset---_0164_Capa-165.png"),
		rl.LoadTexture("assets/drivable_car/Zombie-Tileset---_0165_Capa-166.png"),
		rl.LoadTexture("assets/drivable_car/Zombie-Tileset---_0166_Capa-167.png"),
		rl.LoadTexture("assets/drivable_car/Zombie-Tileset---_0167_Capa-168.png"),
	}

	car_spawn := get_valid_spawn_pos(
		game_map,
		CAR_COLLIDER_R,
		math.clamp(player_spawn.x - 80, 50, map_w - 50),
		math.clamp(player_spawn.x + 80, 50, map_w - 50),
		math.clamp(player_spawn.y - 80, 50, map_h - 50),
		math.clamp(player_spawn.y + 80, 50, map_h - 50),
	)
	if math.abs(car_spawn.x - player_spawn.x) < 5 && math.abs(car_spawn.y - player_spawn.y) < 5 {
		car_spawn = get_valid_spawn_pos(game_map, CAR_COLLIDER_R, 50, map_w - 50, 50, map_h - 50)
	}

	car = Car {
		pos         = car_spawn,
		vel         = {0, 0},
		dir         = .E,
		occupied    = false,
		speed       = CAR_SPEED,
		collider_r  = CAR_COLLIDER_R,
		tex         = car_tex,
		drift_timer = 0,
		prev_dir    = .E,
	}
}

unload_car_textures :: proc() {
	for t in car.tex {rl.UnloadTexture(t)}
}

init_targets :: proc() {
	targets[0] = Target {
		pos    = {1040, 200},
		width  = sc(45),
		height = sc(90),
		hp     = 100,
		max_hp = 100,
	}
	targets[1] = Target {
		pos    = {1160, 150},
		width  = sc(50),
		height = sc(110),
		hp     = 150,
		max_hp = 150,
	}
}

// R key: clear decals and respawn entities.
reset_game :: proc(game_map: ^TiledMap) {
	map_w := f32(game_map.width * game_map.tilewidth)
	map_h := f32(game_map.height * game_map.tileheight)

	casing_count = 0
	blood_spot_count = 0
	clear_grenades()

	for i in 0 ..< MAX_NPCS {
		spawn_p := get_valid_spawn_pos(game_map, NPC_COLLIDER_R, 50, map_w - 50, 50, map_h - 50)
		npcs[i].pos = {
			spawn_p.x - NPC_W * ENTITY_SCALE / 2,
			spawn_p.y - NPC_H * ENTITY_SCALE * 0.7,
		}
		npcs[i].vel = {0, 0}
		npcs[i].hp = npcs[i].max_hp
		npcs[i].destroyed = false
		npcs[i].hit_combo = 0
		npcs[i].state = .Idle
		npcs[i].state_timer = rand.float32_range(1.0, 4.0)
		npcs[i].gather_partner = -1
	}

	player.pos = get_valid_spawn_pos(game_map, PLAYER_COLLIDER_R, 50, map_w - 50, 50, map_h - 50)
}
