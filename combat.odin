package main

import "core:math"
import rl "vendor:raylib"

// =============================================
// SHOOTING, RECOIL, BULLETS & CASINGS
// =============================================

handle_shooting :: proc(gun: Gun, aim: AimState, anim: ^GunAnimState, dt: f32) {
	anim.shoot_cooldown -= dt
	if anim.shoot_cooldown < 0 {
		anim.shoot_cooldown = 0
	}

	trigger := gun.auto_fire ? rl.IsMouseButtonDown(.LEFT) : rl.IsMouseButtonPressed(.LEFT)
	if rl.IsKeyPressed(.SPACE) {
		trigger = true
	}
	if car.occupied {
		trigger = false
	}
	if rl.IsKeyDown(.G) || rl.IsKeyReleased(.G) {
		trigger = false
	}

	if !trigger || anim.shoot_cooldown > 0 {
		return
	}

	anim.shoot_cooldown = gun.fire_rate
	anim.is_animating = true
	anim.current_frame = 0
	anim.anim_timer = 0
	total_shots += 1

	spawn_bullet(gun, aim.gun_origin, aim.aim_angle, aim.is_flipped)
	spawn_casing(gun, aim.gun_origin, aim.aim_angle, aim.is_flipped)

	gunshot_fired_this_frame = true
	gunshot_origin = aim.gun_origin

	cos_a := math.cos(aim.aim_angle)
	sin_a := math.sin(aim.aim_angle)
	muzzle_off := gun.muzzle_offset
	if aim.is_flipped {
		muzzle_off.y = -muzzle_off.y
	}
	muzzle_pos := rl.Vector2 {
		aim.gun_origin.x + (muzzle_off.x * cos_a - muzzle_off.y * sin_a),
		aim.gun_origin.y + (muzzle_off.x * sin_a + muzzle_off.y * cos_a),
	}
	spawn_spark_burst(muzzle_pos, 6)
	spawn_muzzle_smoke(muzzle_pos, 5)

	recoil_offset = rl.Vector2 {
		-cos_a * gun.recoil_force * ENTITY_SCALE,
		-sin_a * gun.recoil_force * ENTITY_SCALE,
	}
	recoil_rot =
		aim.is_flipped ? (gun.recoil_force * 0.8 * ENTITY_SCALE) : (-gun.recoil_force * 0.8 * ENTITY_SCALE)
}

update_recoil :: proc(dt: f32) {
	recoil_offset.x = math.lerp(recoil_offset.x, f32(0), dt * 15.0)
	recoil_offset.y = math.lerp(recoil_offset.y, f32(0), dt * 15.0)
	recoil_rot = math.lerp(recoil_rot, f32(0), dt * 15.0)
}

update_gun_animation :: proc(gun: Gun, anim: ^GunAnimState, dt: f32) {
	if !anim.is_animating {
		return
	}
	anim.anim_timer += dt
	frame_duration := gun.fire_rate / f32(gun.total_frames)
	if anim.anim_timer >= frame_duration {
		anim.anim_timer -= frame_duration
		anim.current_frame += 1
		if anim.current_frame >= gun.total_frames {
			anim.current_frame = 0
			anim.is_animating = false
		}
	}
}

update_casings :: proc(dt: f32) {
	for i in 0 ..< casing_count {
		c := &casings[i]
		if c.grounded {
			continue
		}

		c.z_vel += GRAVITY_Z * dt
		c.z += c.z_vel * dt
		c.pos.x += c.vel.x * dt
		c.pos.y += c.vel.y * dt
		c.rot += c.rot_vel * dt
		c.vel.x *= 0.92
		c.vel.y *= 0.92

		if c.z <= 0 {
			c.z = 0
			if math.abs(c.z_vel) > 50 {
				c.z_vel = -c.z_vel * 0.42
				c.vel.x *= 0.65
				c.vel.y *= 0.65
				c.rot_vel *= 0.5
				c.bounce_cnt += 1
			} else {
				c.z_vel = 0
				c.grounded = true
				c.vel = {0, 0}
				c.rot_vel = 0
				c.rot = math.floor((c.rot + 45.0) / 90.0) * 90.0
			}
		}
	}
}

update_bullets :: proc(game_map: ^TiledMap, dt: f32) {
	for i in 0 ..< MAX_BULLETS {
		b := &bullets[i]
		if !b.active {
			continue
		}

		b.pos.x += b.vel.x * dt
		b.pos.y += b.vel.y * dt

		if b.pos.x < -50 ||
		   b.pos.x > SCREEN_WIDTH + 50 ||
		   b.pos.y < -50 ||
		   b.pos.y > SCREEN_HEIGHT + 50 {
			b.active = false
			continue
		}

		// Scare NPCs when a bullet passes nearby.
		for npc_idx in 0 ..< MAX_NPCS {
			npc := &npcs[npc_idx]
			if npc.destroyed {continue}
			center := rl.Vector2{npc.pos.x + npc.width / 2, npc.pos.y + npc.height / 2}
			pdx := center.x - b.pos.x
			pdy := center.y - b.pos.y
			dist := math.sqrt(pdx * pdx + pdy * pdy)
			if dist < BULLET_FEAR_DIST {
				scare_npc(npc)
			}
		}

		if bullet_hit_npc(b) {continue}
		if bullet_hit_wall(game_map, b) {continue}
		bullet_hit_target(b)
	}
}

scare_npc :: proc(npc: ^NPC) {
	npc.state = .Fleeing
	npc.calm_timer = NPC_CALM_TIME
	if npc.gather_partner >= 0 {
		partner := &npcs[npc.gather_partner]
		partner.gather_partner = -1
		partner.state = .Fleeing
		partner.calm_timer = NPC_CALM_TIME
	}
	npc.gather_partner = -1
}

bullet_hit_npc :: proc(b: ^Bullet) -> bool {
	for npc_idx in 0 ..< MAX_NPCS {
		npc := &npcs[npc_idx]
		if npc.destroyed {continue}

		npc_rect := rl.Rectangle{npc.pos.x, npc.pos.y, npc.width, npc.height}
		if !rl.CheckCollisionPointRec(b.pos, npc_rect) {
			continue
		}

		b.active = false
		npc.hp -= b.damage
		npc.hit_timer = 0.2
		npc.combo_timer = 1.2
		npc.hit_combo += 1

		push_force := 180.0 + f32(npc.hit_combo) * 75.0
		if push_force > 850.0 {push_force = 850.0}
		bullet_len := math.sqrt(b.vel.x * b.vel.x + b.vel.y * b.vel.y)
		if bullet_len > 0 {
			npc.vel.x += (b.vel.x / bullet_len) * push_force
			npc.vel.y += (b.vel.y / bullet_len) * push_force
		}
		npc.tilt_angle = 12.0 + f32(npc.hit_combo) * 3.5
		spawn_blood_burst(b.pos, b.vel, npc.hit_combo)

		if npc.hp <= 0 {
			npc.hp = 0
			npc.destroyed = true
			npc.respawn_t = 5.0
			spawn_blood_burst(
				rl.Vector2{npc.pos.x + npc.width / 2, npc.pos.y + npc.height / 2},
				b.vel,
				10,
			)
		}
		return true
	}
	return false
}

bullet_hit_wall :: proc(game_map: ^TiledMap, b: ^Bullet) -> bool {
	for c in game_map.colliders {
		if rl.CheckCollisionPointRec(b.pos, c) {
			b.active = false
			spawn_spark_burst(b.pos, 8)
			spawn_muzzle_smoke(b.pos, 3)
			return true
		}
	}
	return false
}

bullet_hit_target :: proc(b: ^Bullet) {
	for t_idx in 0 ..< 2 {
		t := &targets[t_idx]
		if t.destroyed {continue}

		t_rect := rl.Rectangle{t.pos.x, t.pos.y, t.width, t.height}
		if !rl.CheckCollisionPointRec(b.pos, t_rect) {
			continue
		}

		b.active = false
		t.hp -= 25.0
		t.hit_timer = 0.15
		t.shake = sc(12.0)
		spawn_spark_burst(b.pos, 12)
		spawn_muzzle_smoke(b.pos, 4)

		if t.hp <= 0 {
			t.hp = 0
			t.destroyed = true
			t.respawn_t = 3.0
			spawn_spark_burst(rl.Vector2{t.pos.x + t.width / 2, t.pos.y + t.height / 2}, 30)
		}
		return
	}
}

draw_casings :: proc() {
	for i in 0 ..< casing_count {
		c := casings[i]
		screen_y := c.pos.y - c.z
		src_rec := rl.Rectangle{0, 0, f32(c.texture.width), f32(c.texture.height)}
		dest_rec := rl.Rectangle {
			c.pos.x,
			screen_y,
			f32(c.texture.width) * c.scale,
			f32(c.texture.height) * c.scale,
		}
		origin := rl.Vector2{dest_rec.width / 2, dest_rec.height / 2}
		rl.DrawTexturePro(c.texture, src_rec, dest_rec, origin, c.rot, rl.WHITE)
	}
}

draw_bullets :: proc() {
	for i in 0 ..< MAX_BULLETS {
		b := bullets[i]
		if !b.active {
			continue
		}

		vel_len := math.sqrt(b.vel.x * b.vel.x + b.vel.y * b.vel.y)
		if vel_len > 0 {
			dir := rl.Vector2{b.vel.x / vel_len, b.vel.y / vel_len}
			tracer_len: f32 = sc(50.0)
			start_pos := rl.Vector2{b.pos.x - dir.x * tracer_len, b.pos.y - dir.y * tracer_len}
			rl.DrawLineEx(start_pos, b.pos, sc(3.5), rl.Color{255, 170, 40, 150})
			rl.DrawLineEx(start_pos, b.pos, sc(1.4), rl.Color{255, 245, 210, 240})
		}

		src_rec := rl.Rectangle{0, 0, f32(b.texture.width), f32(b.texture.height)}
		dest_rec := rl.Rectangle {
			b.pos.x,
			b.pos.y,
			f32(b.texture.width) * BULLET_DRAW_SCALE,
			f32(b.texture.height) * BULLET_DRAW_SCALE,
		}
		origin := rl.Vector2{dest_rec.width / 2, dest_rec.height / 2}
		rl.DrawTexturePro(b.texture, src_rec, dest_rec, origin, b.angle, rl.WHITE)
	}
}
