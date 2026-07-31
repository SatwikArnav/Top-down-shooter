package main

import "core:fmt"
import "core:math"
import "core:math/rand"
import rl "vendor:raylib"

// =============================================
// NPC AI, COLLISIONS & RENDERING
// =============================================

update_npcs :: proc(game_map: ^TiledMap, dt: f32) {
	map_width := f32(game_map.width * game_map.tilewidth)
	map_height := f32(game_map.height * game_map.tileheight)

	for npc_idx in 0 ..< MAX_NPCS {
		npc := &npcs[npc_idx]

		if npc.destroyed {
			update_npc_respawn(npc, game_map, map_width, map_height, dt)
			continue
		}

		update_npc_hit_timers(npc, dt)
		apply_npc_knockback(npc, dt)

		if gunshot_fired_this_frame {
			check_npc_gunshot_reaction(npc)
		}

		is_knocked_back := math.abs(npc.vel.x) >= 5.0 || math.abs(npc.vel.y) >= 5.0
		if !is_knocked_back {
			update_npc_state_machine(npc, npc_idx, game_map, dt)
		} else {
			npc.facing = get_facing_from_velocity(npc.vel.x, npc.vel.y)
		}

		npc.pos.x = math.clamp(npc.pos.x, 20, map_width - npc.width - 20)
		npc.pos.y = math.clamp(npc.pos.y, 20, map_height - npc.height - 20)
		update_npc_animation(npc, dt)
	}
}

update_npc_respawn :: proc(npc: ^NPC, game_map: ^TiledMap, map_w, map_h, dt: f32) {
	npc.respawn_t -= dt
	if npc.respawn_t > 0 {
		return
	}
	npc.destroyed = false
	npc.hp = npc.max_hp
	npc.hit_combo = 0
	npc.vel = {0, 0}
	spawn_p := get_valid_spawn_pos(game_map, NPC_COLLIDER_R, 50, map_w - 50, 50, map_h - 50)
	npc.pos = {
		spawn_p.x - NPC_W * ENTITY_SCALE / 2,
		spawn_p.y - NPC_H * ENTITY_SCALE * 0.7,
	}
	npc.state = .Walking
	npc.state_timer = rand.float32_range(2.0, 4.0)
	npc.facing = cast(Facing)rand.int32_range(0, 4)
}

update_npc_hit_timers :: proc(npc: ^NPC, dt: f32) {
	if npc.combo_timer > 0 {
		npc.combo_timer -= dt
		if npc.combo_timer <= 0 {npc.hit_combo = 0}
	}
	if npc.hit_timer > 0 {npc.hit_timer -= dt}
	npc.tilt_angle = math.lerp(npc.tilt_angle, f32(0), dt * 8.0)
}

apply_npc_knockback :: proc(npc: ^NPC, dt: f32) {
	npc.pos.x += npc.vel.x * dt
	npc.pos.y += npc.vel.y * dt
	npc.vel.x *= 0.88
	npc.vel.y *= 0.88
}

check_npc_gunshot_reaction :: proc(npc: ^NPC) {
	dx := npc.pos.x - gunshot_origin.x
	dy := npc.pos.y - gunshot_origin.y
	if math.sqrt(dx * dx + dy * dy) < NPC_FLEE_TRIGGER {
		scare_npc(npc)
	}
}

update_npc_state_machine :: proc(npc: ^NPC, npc_idx: int, game_map: ^TiledMap, dt: f32) {
	switch npc.state {
	case .Idle:
		update_npc_idle(npc, npc_idx, dt)
	case .Walking:
		update_npc_walking(npc, game_map, dt)
	case .Gathering:
		update_npc_gathering(npc, game_map, dt)
	case .Fleeing:
		update_npc_fleeing(npc, game_map, dt)
	}
}

update_npc_idle :: proc(npc: ^NPC, npc_idx: int, dt: f32) {
	npc.state_timer -= dt
	if npc.state_timer > 0 {
		return
	}

	if rand.float32() < 0.3 {
		best_dist: f32 = 120.0
		best_idx: i32 = -1
		for j in 0 ..< MAX_NPCS {
			if i32(j) == i32(npc_idx) {continue}
			other := &npcs[j]
			if other.destroyed || other.state != .Idle || other.gather_partner >= 0 {continue}
			ox := other.pos.x - npc.pos.x
			oy := other.pos.y - npc.pos.y
			d := math.sqrt(ox * ox + oy * oy)
			if d < best_dist {
				best_dist = d
				best_idx = i32(j)
			}
		}
		if best_idx >= 0 {
			start_npc_gathering(npc, npc_idx, best_idx)
			return
		}
	}

	npc.state = .Walking
	npc.state_timer = rand.float32_range(1.5, 3.0)
	npc.facing = cast(Facing)rand.int32_range(0, 4)
}

start_npc_gathering :: proc(npc: ^NPC, npc_idx: int, partner_idx: i32) {
	npc.state = .Gathering
	npc.state_timer = rand.float32_range(3.0, 6.0)
	npc.gather_partner = partner_idx
	partner := &npcs[partner_idx]
	partner.state = .Gathering
	partner.state_timer = npc.state_timer
	partner.gather_partner = i32(npc_idx)
	if npc.pos.x < partner.pos.x {
		npc.facing = .Right
		partner.facing = .Left
	} else {
		npc.facing = .Left
		partner.facing = .Right
	}
}

update_npc_walking :: proc(npc: ^NPC, game_map: ^TiledMap, dt: f32) {
	move_v := rl.Vector2{0, 0}
	switch npc.facing {
	case .Up:
		move_v.y = -NPC_WALK_SPEED * dt
	case .Down:
		move_v.y = NPC_WALK_SPEED * dt
	case .Left:
		move_v.x = -NPC_WALK_SPEED * dt
	case .Right:
		move_v.x = NPC_WALK_SPEED * dt
	}

	center := rl.Vector2{npc.pos.x + npc.width / 2, npc.pos.y + npc.height * 0.7}
	next_center := rl.Vector2{center.x + move_v.x, center.y + move_v.y}
	if !is_in_map_collider(game_map, next_center, NPC_COLLIDER_R) {
		npc.pos.x += move_v.x
		npc.pos.y += move_v.y
	} else {
		npc.facing = cast(Facing)rand.int32_range(0, 4)
		npc.state_timer = rand.float32_range(1.0, 2.5)
	}

	npc.state_timer -= dt
	if npc.state_timer <= 0 {
		npc.state = .Idle
		npc.state_timer = rand.float32_range(2.0, 4.0)
	}
}

update_npc_gathering :: proc(npc: ^NPC, game_map: ^TiledMap, dt: f32) {
	if npc.gather_partner >= 0 {
		gp := &npcs[npc.gather_partner]
		gdx := gp.pos.x + gp.width / 2 - (npc.pos.x + npc.width / 2)
		gdy := gp.pos.y + gp.height / 2 - (npc.pos.y + npc.height / 2)
		gdist := math.sqrt(gdx * gdx + gdy * gdy)
		if gdist > NPC_GATHER_DIST && gdist > 0.1 {
			approach_speed: f32 = NPC_WALK_SPEED * 0.8
			step_x := (gdx / gdist) * approach_speed * dt
			step_y := (gdy / gdist) * approach_speed * dt
			center := rl.Vector2{npc.pos.x + npc.width / 2, npc.pos.y + npc.height * 0.7}
			if !is_in_map_collider(game_map, {center.x + step_x, center.y}, NPC_COLLIDER_R) {
				npc.pos.x += step_x
			}
			if !is_in_map_collider(game_map, {center.x, center.y + step_y}, NPC_COLLIDER_R) {
				npc.pos.y += step_y
			}
		}
		if math.abs(gdx) > math.abs(gdy) {
			npc.facing = gdx > 0 ? .Right : .Left
		} else {
			npc.facing = gdy > 0 ? .Down : .Up
		}
	}

	npc.state_timer -= dt
	if npc.state_timer <= 0 {
		end_npc_gathering(npc)
	}
}

end_npc_gathering :: proc(npc: ^NPC) {
	if npc.gather_partner >= 0 {
		partner := &npcs[npc.gather_partner]
		partner.gather_partner = -1
		if partner.state == .Gathering {
			partner.state = .Idle
			partner.state_timer = rand.float32_range(1.0, 2.0)
		}
	}
	npc.gather_partner = -1
	npc.state = .Idle
	npc.state_timer = rand.float32_range(1.0, 2.0)
}

update_npc_fleeing :: proc(npc: ^NPC, game_map: ^TiledMap, dt: f32) {
	dx := npc.pos.x - player.pos.x
	dy := npc.pos.y - player.pos.y
	dist := math.sqrt(dx * dx + dy * dy)
	if dist > 0.1 {
		flee_x := (dx / dist) * NPC_FLEE_SPEED * dt
		flee_y := (dy / dist) * NPC_FLEE_SPEED * dt
		center := rl.Vector2{npc.pos.x + npc.width / 2, npc.pos.y + npc.height * 0.7}
		if !is_in_map_collider(game_map, {center.x + flee_x, center.y}, NPC_COLLIDER_R) {
			npc.pos.x += flee_x
		}
		if !is_in_map_collider(game_map, {center.x, center.y + flee_y}, NPC_COLLIDER_R) {
			npc.pos.y += flee_y
		}
		npc.facing = get_facing_from_velocity(dx, dy)
	}

	if dist > NPC_SAFE_DIST {
		npc.calm_timer -= dt
		if npc.calm_timer <= 0 {
			npc.state = .Idle
			npc.state_timer = rand.float32_range(2.0, 4.0)
		}
	} else {
		npc.calm_timer = NPC_CALM_TIME
	}
}

update_npc_animation :: proc(npc: ^NPC, dt: f32) {
	npc.anim_timer += dt
	is_moving := npc.state == .Walking || npc.state == .Fleeing
	anim_max_frames: i32 = is_moving ? 4 : 3
	anim_speed: f32 = npc.state == .Fleeing ? 0.12 : 0.25
	if npc.anim_timer >= anim_speed {
		npc.anim_timer = 0
		npc.anim_frame = (npc.anim_frame + 1) % anim_max_frames
	}
}

resolve_entity_collisions :: proc() {
	// NPC-NPC
	for i in 0 ..< MAX_NPCS {
		if npcs[i].destroyed {continue}
		ci_x := npcs[i].pos.x + npcs[i].width / 2
		ci_y := npcs[i].pos.y + npcs[i].height * 0.7
		for j in (i + 1) ..< MAX_NPCS {
			if npcs[j].destroyed {continue}
			cj_x := npcs[j].pos.x + npcs[j].width / 2
			cj_y := npcs[j].pos.y + npcs[j].height * 0.7
			sdx := ci_x - cj_x
			sdy := ci_y - cj_y
			dist := math.sqrt(sdx * sdx + sdy * sdy)
			min_dist := NPC_COLLIDER_R * 2
			if dist < min_dist && dist > 0.01 {
				overlap := (min_dist - dist) * 0.5
				nx := sdx / dist
				ny := sdy / dist
				npcs[i].pos.x += nx * overlap
				npcs[i].pos.y += ny * overlap
				npcs[j].pos.x -= nx * overlap
				npcs[j].pos.y -= ny * overlap
			} else if dist <= 0.01 {
				npcs[i].pos.x += rand.float32_range(-2, 2)
				npcs[j].pos.x += rand.float32_range(-2, 2)
			}
		}
	}

	// NPC-Player (skip when driving)
	if !car.occupied {
		for i in 0 ..< MAX_NPCS {
			if npcs[i].destroyed {continue}
			ci_x := npcs[i].pos.x + npcs[i].width / 2
			ci_y := npcs[i].pos.y + npcs[i].height * 0.7
			pdx := ci_x - player.pos.x
			pdy := ci_y - player.pos.y
			pdist := math.sqrt(pdx * pdx + pdy * pdy)
			min_dist := NPC_COLLIDER_R + PLAYER_COLLIDER_R
			if pdist < min_dist && pdist > 0.01 {
				overlap := min_dist - pdist
				npcs[i].pos.x += (pdx / pdist) * overlap
				npcs[i].pos.y += (pdy / pdist) * overlap
			}
		}
	}

	// Car-NPC
	for i in 0 ..< MAX_NPCS {
		if npcs[i].destroyed {continue}
		ci_x := npcs[i].pos.x + npcs[i].width / 2
		ci_y := npcs[i].pos.y + npcs[i].height * 0.7
		cdx := ci_x - car.pos.x
		cdy := ci_y - car.pos.y
		cdist := math.sqrt(cdx * cdx + cdy * cdy)
		min_c := NPC_COLLIDER_R + car.collider_r
		if cdist < min_c && cdist > 0.01 {
			overlap := min_c - cdist
			npcs[i].pos.x += (cdx / cdist) * overlap
			npcs[i].pos.y += (cdy / cdist) * overlap
		}
	}
}

clamp_npcs_to_map :: proc(map_width, map_height: f32) {
	for i in 0 ..< MAX_NPCS {
		if npcs[i].destroyed {continue}
		npcs[i].pos.x = math.clamp(npcs[i].pos.x, 20, map_width - npcs[i].width - 20)
		npcs[i].pos.y = math.clamp(npcs[i].pos.y, 20, map_height - npcs[i].height - 20)
	}
}

draw_npcs :: proc() {
	for npc_idx in 0 ..< MAX_NPCS {
		npc := npcs[npc_idx]
		if npc.destroyed {
			rl.DrawText(
				fmt.ctprintf("RESPAWNING (%.1fs)", npc.respawn_t),
				i32(npc.pos.x - sc(30)),
				i32(npc.pos.y - sc(40)),
				font_sc(12),
				rl.RED,
			)
			continue
		}

		is_moving := npc.state == .Walking || npc.state == .Fleeing
		src_rec := rl.Rectangle{f32(npc.anim_frame * 16), 0, 16, 32}
		dest_rec := rl.Rectangle {
			npc.pos.x + npc.width / 2,
			npc.pos.y + npc.height,
			npc.width,
			npc.height,
		}
		origin := rl.Vector2{npc.width / 2, npc.height}

		tint := rl.WHITE
		if npc.hit_timer > 0 {tint = rl.Color{255, 120, 120, 255}}

		tex := is_moving ? npc.tex_walk[npc.facing] : npc.tex_idle[npc.facing]
		rl.DrawTexturePro(tex, src_rec, dest_rec, origin, npc.tilt_angle, tint)

		if npc.hp < npc.max_hp {
			bar_w := npc.width * 1.3
			bar_h: f32 = sc(5)
			bar_x := npc.pos.x - (bar_w - npc.width) / 2
			bar_y := npc.pos.y - sc(14)
			hp_ratio := npc.hp / npc.max_hp
			rl.DrawRectangleV({bar_x, bar_y}, {bar_w, bar_h}, rl.DARKGRAY)
			rl.DrawRectangleV({bar_x, bar_y}, {bar_w * hp_ratio, bar_h}, rl.RED)
			rl.DrawRectangleLinesEx({bar_x, bar_y, bar_w, bar_h}, sc(1), rl.WHITE)
		}

		if npc.state == .Fleeing {
			rl.DrawText(
				"!",
				i32(npc.pos.x + npc.width / 2 - sc(4)),
				i32(npc.pos.y - sc(30)),
				font_sc(20),
				rl.RED,
			)
		}
		if npc.state == .Gathering {
			rl.DrawText(
				"...",
				i32(npc.pos.x + npc.width / 2 - sc(8)),
				i32(npc.pos.y - sc(24)),
				font_sc(14),
				rl.LIGHTGRAY,
			)
		}
		if npc.hit_combo > 0 {
			combo_txt := fmt.ctprintf("x%d", npc.hit_combo)
			rl.DrawText(combo_txt, i32(npc.pos.x), i32(npc.pos.y - sc(44)), font_sc(12), rl.YELLOW)
		}
	}
}

draw_npc_shadows :: proc() {
	for npc_idx in 0 ..< MAX_NPCS {
		npc := npcs[npc_idx]
		if !npc.destroyed {
			rl.DrawEllipse(
				i32(npc.pos.x + npc.width / 2),
				i32(npc.pos.y + npc.height),
				npc.width * 0.4,
				sc(6),
				rl.Color{0, 0, 0, 80},
			)
		}
	}
}
